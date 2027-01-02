local _, addon = ...
-- What GuildCopies compares and hands over: the live public records of each
-- service, who answers for them, how they travel and how they are stored.
local Records = { maxBody = 3000 }
addon.GuildCopyRecords = Records

local CalendarWire, CompetitionWire = addon.CalendarWire, addon.CompetitionWire
local OrderWire, Order = addon.OrderWire, addon.Order
local Event, Races, Exchange = addon.CalendarEvent, addon.CompetitionModel, addon.RecipeExchangeModel
local fields = addon.fields

-- One table for each kind of copy. `accept` stores one that a third member handed
-- over. `place` gives the table that holds what it describes, its key there and,
-- when the key does not say it all, the name that all its versions share. The
-- rows of a `bundle` travel together, although each member may hold different
-- ones. `answers` is the service whose members told something of their own about
-- the record: they repeat it to who has just received it.
local kinds = {
    E = { answers = "calendar" },
    B = { bundle = true },
    A = {},
    -- What is reserved of the loot of a raid, one row at a time.
    L = {},
    C = { answers = "competitions" },
    X = {},
    O = {},
    W = { bundle = true },
}

-- The body inside the frames of a native packet.
local function body(frames)
    local parts = {}
    for index, frame in ipairs(frames or {}) do
        parts[index] = frame:match("^D|%x+|%d+|%d+|(.*)$")
    end
    return table.concat(parts)
end

-- Joins the rows that fit in one answer.
local function join(rows, head)
    local size, kept = #head, { head }
    for _, row in ipairs(rows) do
        size = size + #row + 1
        if size > Records.maxBody then
            break
        end
        kept[#kept + 1] = row
    end
    return kept[2] and table.concat(kept, ";") or nil
end

-- An author and an identifier, as most records are keyed.
local function firstTwo(text)
    local parts = fields(text, "|")
    return parts[1] .. ":" .. (parts[2] or "")
end

local function calendarItems(core, at, actor, visit)
    local service = core.calendar
    local function publish(packets)
        return function()
            service.transport:enqueue(packets())
        end
    end
    local function version(key, row, record)
        visit({
            kind = "E",
            actor = row.actor,
            id = key,
            stamp = row.revision .. ":" .. row.changed .. (row.cancelled and "X" or ""),
            copied = record.unconfirmed and record.unconfirmed[row.actor],
            bodies = function()
                return { { "E", row.actor, CalendarWire.pack(row) } }
            end,
            publish = publish(function()
                return CalendarWire.fragments(row)
            end),
        })
    end
    local function answers(key, event, record)
        for _, lead in ipairs({ "R", "P" }) do
            for target, row in pairs(lead == "R" and record.responses or record.decisions) do
                if row.actor == actor then
                    visit({
                        kind = lead,
                        actor = actor,
                        id = key .. ":" .. target,
                        stamp = row.revision,
                        copied = row.copied,
                        publish = publish(function()
                            return { CalendarWire.action(lead, event, row) }
                        end),
                    })
                end
            end
        end
    end
    local function roster(key, event, record)
        local total, sum, actors, waiting = 0, 0, {}, {}
        for _, rows in ipairs({ record.responses, record.decisions }) do
            for _, row in pairs(rows) do
                total, sum = total + 1, sum + row.revision
                actors[row.actor] = actors[row.actor] or not row.copied
                waiting[row.actor] = waiting[row.actor] or row.copied
            end
        end
        visit({
            kind = "B",
            actors = actors,
            waiting = waiting,
            id = key,
            stamp = total .. ":" .. sum,
            bodies = function(offline)
                local list = {}
                for _, row in pairs(record.responses) do
                    if not row.copied and offline(row.actor) then
                        list[#list + 1] =
                            table.concat({ "R", row.actor, row.revision, row.at, row.status, row.role }, ",")
                    end
                end
                for target, row in pairs(record.decisions) do
                    if not row.copied and offline(row.actor) then
                        list[#list + 1] = table.concat(
                            { "P", row.actor, row.revision, row.at, target, row.choice, row.response },
                            ","
                        )
                    end
                end
                table.sort(list, function(a, b)
                    return a > b
                end)
                local text = join(list, event.owner .. "," .. event.id)
                return text and { { "B", event.owner, text } } or {}
            end,
        })
    end
    for key, record in pairs(service:data() or {}) do
        local event = record.current
        if event.start + event.duration * 60 > at then
            local authored = record.authored or record.origin
            for _, row in ipairs({ authored, event.actor ~= authored.actor and event or nil }) do
                if not actor or row.actor == actor then
                    version(key, row, record)
                end
            end
            if not event.cancelled then
                if actor then
                    answers(key, event, record)
                else
                    roster(key, event, record)
                end
            end
        end
    end
end

function kinds.E.accept(core, actor, text, at)
    local event = CalendarWire.unpack(text, at)
    if event and event.start + event.duration * 60 > at then
        return core.calendar:acceptSnapshot(event, actor, at, "COPY")
    end
end

function kinds.E.place(core, _, text)
    return core.calendar:data(), firstTwo(text)
end

function kinds.B.accept(core, _, text, at, offline)
    local rows = fields(text, ";")
    local owner, id = rows[1]:match("^([^,]+),(%x+)$")
    local event, any = { owner = owner, id = id }, false
    for index = 2, owner and math.min(#rows, 2 * Event.maxParticipants + 1) or 1 do
        local lead, actor, revision, stamp, rest = rows[index]:match("^([RP]),([^,]+),(%d+),(%d+),(.+)$")
        revision, stamp = addon.RecordWire.number(revision), addon.RecordWire.number(stamp)
        if revision and stamp and offline(actor) then
            local detail = rest:gsub(",", "|")
            local message = ("%s|%s|%s|%.0f|%.0f|%s"):format(
                lead,
                event.owner,
                event.id,
                revision,
                stamp,
                detail
            )
            local kind, action = CalendarWire.decodeAction(message, at)
            if kind and core.calendar:acceptAction(kind, action, actor, at, "COPY") then
                any = true
            end
        end
    end
    return any
end

function kinds.B.place(core, _, text)
    local event, lead, author, rest = text:match("^([^;]+);([RP]),([^,]+),%d+,%d+,(.+)$")
    if not event then
        return nil, text
    end
    local target = lead == "R" and author or rest:match("^[^,]+")
    local record = core.calendar:get((event:gsub(",", ":")))
    return record and (lead == "R" and record.responses or record.decisions),
        target,
        table.concat({ event, lead, target }, "|")
end

local function reserveItems(core, at, actor, visit)
    local service = core.calendar
    for key, record in pairs(service:data() or {}) do
        local event = record.current
        if record.loot and not event.cancelled and Event.finish(event) > at then
            local function offer(row, id)
                if not actor or row.actor == actor then
                    visit({
                        kind = "L",
                        actor = row.actor,
                        id = id,
                        stamp = row.revision .. ":" .. row.at,
                        copied = row.copied,
                        bodies = function()
                            return { { "L", row.actor, CalendarWire.action("L", event, row) } }
                        end,
                        publish = function()
                            service.transport:enqueue({ CalendarWire.action("L", event, row) })
                        end,
                    })
                end
            end
            for slot, row in pairs(record.loot) do
                offer(row, key .. ":" .. slot)
            end
            for slot, row in pairs(record.spare or {}) do
                offer(row, key .. ":" .. slot .. ":" .. row.actor)
            end
        end
    end
end

function kinds.L.accept(core, actor, text, at)
    local lead, action = CalendarWire.decodeAction(text, at)
    return lead == "L" and core.calendar:acceptAction(lead, action, actor, at, "COPY")
end

function kinds.L.place(core, actor, text)
    local lead, action = CalendarWire.decodeAction(text, math.huge)
    if lead ~= "L" then
        return nil, text
    end
    local key = Event.key(action.owner, action.id)
    local record = core.calendar:get(key)
    action.actor = actor
    local rows = record and addon.RaidReserves.place(record, action)
    return rows, action.slot, key .. "|" .. action.slot .. (action.target == actor and "|" or "")
end

local function announcementItems(core, at, actor, visit)
    local service = core.announcements
    for id, row in pairs(service:data() or {}) do
        if row.expires > at and (not actor or row.actor == actor) then
            visit({
                kind = "A",
                actor = row.actor,
                id = id,
                stamp = row.state .. row.revision,
                copied = row.copied,
                bodies = function()
                    return { { "A", row.actor, body(service.codec.fragments(row)) } }
                end,
                publish = function()
                    service.transport:enqueue(service.codec.fragments(row), nil, id)
                end,
            })
        end
    end
end

function kinds.A.accept(core, actor, text, at)
    local row = core.announcements.codec.unpack(text, at)
    return row and core.announcements:acceptSnapshot(row, actor, at, "COPY")
end

function kinds.A.place(core, _, text)
    return core.announcements:data(), firstTwo(text)
end

local function raceItems(core, at, actor, visit)
    local service = core.competitions
    local function send(packets)
        service.transport:enqueue(packets)
    end
    local function part(kind, key, stamp, packets)
        visit({
            kind = kind,
            actor = actor,
            id = key,
            stamp = stamp,
            publish = function()
                send(packets())
            end,
        })
    end
    for key, record in pairs(service:data() or {}) do
        local event = record.event
        if not record.seal and at < Races.limit(event) then
            local revision, cancelled = event.revision or 0, record.cancelled
            if not actor or event.owner == actor then
                visit({
                    kind = "C",
                    actor = event.owner,
                    id = key,
                    stamp = revision
                        .. ":"
                        .. (event.edited or 0)
                        .. ":"
                        .. (cancelled and cancelled.at or 0),
                    copied = record.copied or record.base ~= nil,
                    bodies = function()
                        local rows = { { "C", event.owner, body(CompetitionWire.event(event)) } }
                        if revision > 0 then
                            rows[2] =
                                { "C", record.editor or event.owner, body(CompetitionWire.revision(event)) }
                        end
                        if cancelled then
                            rows[#rows + 1] =
                                { "X", cancelled.actor, CompetitionWire.action("X", event, cancelled.at) }
                        end
                        return rows
                    end,
                    publish = function(recipient)
                        send(CompetitionWire.event(event))
                        if revision > 0 then
                            send(CompetitionWire.revision(event))
                        end
                        if cancelled then
                            send({ CompetitionWire.action("X", event, cancelled.at) })
                        else
                            service:recoverRoster(record, recipient)
                            service:recoverLedger(record, recipient, key)
                        end
                    end,
                })
            end
            if actor and record.editor == actor then
                part("V", key, revision, function()
                    return CompetitionWire.revision(event)
                end)
            end
            if actor and cancelled and not cancelled.copied and cancelled.actor == actor then
                part("X", key, cancelled.at, function()
                    return { CompetitionWire.action("X", event, cancelled.at) }
                end)
            end
            local player = actor and not cancelled and record.players[actor]
            local departed = actor and not cancelled and record.departed and record.departed[actor]
            if player then
                part("J", key, player.revision, function()
                    return {
                        CompetitionWire.action(
                            "J",
                            event,
                            ("%d|%d|%d"):format(player.team, player.at, player.revision)
                        ),
                    }
                end)
            elseif departed then
                part("Q", key, departed.revision, function()
                    return {
                        CompetitionWire.action(
                            "Q",
                            event,
                            ("%s|%d|%d"):format(actor, departed.at, departed.revision)
                        ),
                    }
                end)
            end
        end
    end
end

local function tournamentItems(core, at, actor, visit)
    local service, codec = core.competitions.tournaments, addon.TournamentWire
    for key, record in pairs(service:data() or {}) do
        local header = record.header
        local author = record.editor or header.owner
        if not header.closed and header.finish > at and (not actor or author == actor) then
            local stages = {}
            for id, revision in pairs(header.stages) do
                local stage = record.stages[id]
                if stage and stage.revision == revision then
                    stages[#stages + 1] = stage
                end
            end
            visit({
                kind = "T",
                actor = author,
                id = key,
                stamp = header.revision .. ":" .. #stages,
                copied = record.copied or record.base ~= nil,
                bodies = function()
                    local rows = { { "C", author, codec.headerBody(header) } }
                    for index, stage in ipairs(stages) do
                        rows[index + 1] = { "C", author, codec.stageBody(stage) }
                    end
                    return rows
                end,
                publish = function()
                    local transport = core.competitions.transport
                    transport:enqueue(codec.header(header), nil, "T:" .. key)
                    for _, stage in ipairs(stages) do
                        transport:enqueue(codec.stage(stage), nil, "U:" .. key .. ":" .. stage.id)
                    end
                end,
            })
        end
    end
end

function kinds.C.accept(core, actor, text, at)
    local row = CompetitionWire.unpack(text, at)
    if row and (row.packet ~= "E" or Races.limit(row) > at) then
        return core.competitions:acceptSnapshot(row, actor, at, "COPY")
    end
end

-- A race, a tournament ("T") or one of its stages ("U").
local function competition(core, text)
    local races, parts = core.competitions, fields(text, "|")
    local packet = parts[1]
    if packet == "T" or packet == "U" then
        return races.tournaments:data(), (parts[2] or "") .. ":" .. (parts[packet == "U" and 4 or 3] or "")
    end
    return races:data(), (parts[2] or "") .. ":" .. (parts[3] or "")
end

function kinds.C.place(core, _, text)
    local rows, key = competition(core, text)
    return rows, key, table.concat({ text:match("^([^|]*)|([^|]*)|([^|]*)") }, "|")
end

function kinds.X.accept(core, actor, text, at)
    local lead, row = CompetitionWire.decodeAction(text, at)
    return lead == "X" and core.competitions:acceptAction(lead, row, actor, at, "COPY")
end

function kinds.X.place(core, _, text)
    return competition(core, text)
end

local function orderItems(core, at, actor, visit)
    local data = core.crafting:data(false)
    for key, order in pairs(data and data.shared or {}) do
        if (not actor or order.owner == actor) and Order.open(order, at) then
            visit({
                kind = "O",
                actor = order.owner,
                id = key,
                stamp = order.revision,
                copied = order.copied,
                bodies = function()
                    return {
                        {
                            "O",
                            order.owner,
                            order.id .. "," .. order.revision .. "," .. OrderWire.pack(order),
                        },
                    }
                end,
                publish = function()
                    core.crafting:publish(order)
                end,
            })
        end
    end
end

function kinds.O.accept(core, actor, text, at)
    local id, revision, packed = text:match("^(%x+),(%d+),(.+)$")
    revision = OrderWire.number(revision, 1, 4294967295)
    local order = addon.isHex(id, 16) and revision and OrderWire.unpack(packed, id, revision, actor, at)
    return order and not order.target and Order.open(order, at) and core.crafting:acceptSnapshot(order, true)
end

function kinds.O.place(core, actor, text)
    local data = core.crafting:data(false)
    return data and data.shared, Order.key(actor, text:match("^%x+") or "")
end

local function recipeItems(core, at, actor, visit)
    local guild = core.guild
    for owner, rows in pairs(guild.recipeExchange or {}) do
        if actor == owner then
            for id, row in pairs(rows) do
                if Exchange.active(row, at) then
                    visit({
                        kind = "W",
                        actor = owner,
                        id = id,
                        stamp = row.revision,
                        copied = row.copied,
                        publish = function()
                            core.recipes:enqueue(row)
                        end,
                    })
                end
            end
        elseif not actor then
            local total, sum, copied = 0, 0, nil
            for _, row in pairs(rows) do
                if Exchange.active(row, at) then
                    total, sum, copied = total + 1, sum + row.revision, copied or row.copied
                end
            end
            if total > 0 then
                visit({
                    kind = "W",
                    actor = owner,
                    id = "",
                    stamp = total .. ":" .. sum,
                    copied = copied,
                    bodies = function()
                        local list = {}
                        for _, row in pairs(rows) do
                            if Exchange.active(row, at) then
                                list[#list + 1] = Exchange.encode(row)
                            end
                        end
                        table.sort(list)
                        return { { "W", owner, join(list, "W") } }
                    end,
                })
            end
        end
    end
end

function kinds.W.accept(core, actor, text, at)
    local any = false
    for index, packed in ipairs(fields(text, ";")) do
        local row = index > 1 and index <= Exchange.limit + 1 and Exchange.decode(packed, at)
        if row and Exchange.active(row, at) and core.recipes:acceptListing(actor, row, true) then
            any = true
        end
    end
    return any
end

function kinds.W.place(core, actor, text)
    local found, spell = text:match(";D|(%u)|%a+|%d+|(%d+)|")
    local key = (found or "") .. ":" .. (spell or "")
    return (core.guild.recipeExchange or {})[actor], key, actor .. "|" .. key
end

-- Most useful first: an answer has a limited size.
local sources = {
    { service = "calendar", items = calendarItems },
    { service = "competitions", items = raceItems },
    { service = "competitions", items = tournamentItems },
    { service = "announcements", items = announcementItems },
    { service = "crafting", items = orderItems },
    { service = "recipes", items = recipeItems },
    { service = "calendar", items = reserveItems },
}

--- Visits the live public records in the order they should travel. With
--- `actor`, only what that member answers for, one item for each row.
function Records.each(core, at, actor, visit)
    for _, source in ipairs(sources) do
        local service = core[source.service]
        if service.transport or service.registered then
            source.items(core, at, actor, visit)
        end
    end
end

local services = { "calendar", "competitions", "announcements", "crafting", "recipes" }

--- Drops every copy that `actor` did not confirm.
function Records.forget(core, actor)
    for _, name in ipairs(services) do
        core[name]:forgetCopies(actor)
    end
end

--- Asks again the ordinary way, for an author with an earlier version.
function Records.ask(core)
    for _, name in ipairs(services) do
        core[name]:touch()
    end
end

--- The parts of a copy that are compared and stored one by one.
function Records.split(kind, text)
    if not (kinds[kind] and kinds[kind].bundle) then
        return { text }
    end
    local rows, list = fields(text, ";"), {}
    for index = 2, math.min(#rows, 2 * Event.maxParticipants + 1) do
        list[index - 1] = rows[1] .. ";" .. rows[index]
    end
    return list
end

--- Names what a copy describes, the same for all its versions, and tells
--- whether this client already holds something about it.
function Records.subject(core, kind, actor, text)
    if not kinds[kind] then
        return kind .. "|" .. text, false
    end
    local rows, key, name = kinds[kind].place(core, actor, text)
    return kind .. "|" .. tostring(name or key), rows and rows[key] and true or false
end

--- Stores a copy that a third member handed over. `offline` tells whether a
--- member is away: nobody speaks for who is online.
function Records.accept(core, lead, actor, text, at, offline)
    if not kinds[lead] or (lead ~= "B" and not offline(actor)) then
        return false
    end
    return kinds[lead].accept(core, actor, text, at, offline) or false
end

--- The service whose members repeat what they said of a record of this kind.
function Records.answers(kind)
    return kinds[kind] and kinds[kind].answers
end

--- Whether a third member may hand the item over: only what it received from
--- the author, so that a false copy never travels further.
function Records.relayed(item, offline)
    if item.copied then
        return false
    elseif item.actor then
        return offline(item.actor)
    end
    for actor, direct in pairs(item.actors) do
        if direct and offline(actor) then
            return true
        end
    end
    return false
end

--- A short mark of one version of an item.
function Records.digest(item)
    local text = table.concat({ item.kind, item.actor or "", item.id, item.stamp }, "|")
    local value = 7
    for index = 1, #text do
        value = (value * 48271 + text:byte(index)) % 2147483647
    end
    return ("%08x"):format(value)
end
