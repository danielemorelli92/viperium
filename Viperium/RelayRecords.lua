local _, addon = ...
local Records = {}
addon.RelayRecords = Records

Records.kinds = { "A", "E", "O", "G", "R", "C", "F" }
local day, max = 86400, 4294967295

local function key(row)
    return row.owner .. ":" .. row.id
end
Records.key = key

function Records.offline(core, guid)
    local member = core.roster and core.roster.members[guid]
    return member and member.presence == "memberStatusOffline"
end

function Records.pack(row)
    local fields = {
        row.owner,
        row.id,
        row.revision,
        row.observedAt,
        row.expires,
        row.active and "1" or "0",
        addon.RecordWire.escape(row.label),
    }
    return table.concat(fields, "|")
end

function Records.unpack(kind, payload, at)
    local owner, id, revision, observed, expires, active, raw =
        payload:match("^([^|]+)|([^|]+)|(%d+)|(%d+)|(%d+)|([01])|(.*)$")
    revision, observed, expires = tonumber(revision), tonumber(observed), tonumber(expires)
    if
        not addon.isGUID(owner)
        or not addon.isInteger(revision, 1, max)
        or not addon.isInteger(observed, 1, at + 120)
        or not addon.isInteger(expires, at + 1, math.min(max, at + 181 * day))
    then
        return nil
    end
    if kind == "R" then
        local direction, spell = id:match("^([WO]):(%d+)$")
        if not direction or not addon.isInteger(tonumber(spell), 1, max) then
            return nil
        end
    elseif not addon.isHex(id, 16) then
        return nil
    end
    local label = addon.RecordWire.unescape(raw)
    if
        not addon.CalendarEvent.validText(label, active == "1" and 1 or 0, 180)
        or (active == "0" and label ~= "")
    then
        return nil
    end
    if active == "1" and (kind == "O" or kind == "R") then
        local item, amount = label:match("^(%d+):(%d+)$")
        if
            not addon.isInteger(tonumber(item), 1, max)
            or not addon.isInteger(tonumber(amount), 1, kind == "O" and addon.Order.maxQuantity or 2)
        then
            return nil
        end
    end
    return {
        kind = kind,
        owner = owner,
        id = id,
        revision = revision,
        observedAt = observed,
        expires = expires,
        label = label,
        active = active == "1",
    }
end

-- Whether the guild deleted the event this copy describes.
function Records.removed(core, row)
    local kind = row.kind == "F" and "C" or row.kind
    return (kind == "E" or kind == "C") and core.competitions.removals:has(kind, key(row))
end

function Records.direct(core, row)
    local guild, id, kind = core.guild, key(row), row.kind
    if kind == "A" then
        return guild.announcements and guild.announcements[id]
    end
    if kind == "E" then
        return guild.calendar and guild.calendar[id]
    end
    if kind == "G" then
        return guild.signals and guild.signals[id]
    end
    if kind == "R" then
        return core.recipes:row(row.owner, row.id)
    end
    if kind == "C" then
        return guild.competitions and guild.competitions[id]
    end
    if kind == "F" then
        return guild.competitionResults and guild.competitionResults[id]
    end
    local craft, order = guild.crafting, addon.Order.key(row.owner, row.id)
    return craft and (craft.shared[order] or craft.closed and craft.closed[order])
end

function Records.allowed(core, kind, owner)
    if not Records.offline(core, owner) then
        return false
    end
    local capability = kind == "A" and "publishAnnouncement"
        or kind == "E" and "createEvent"
        or (kind == "C" or kind == "F") and "createRestrictedEvent"
    return not capability or addon.Permissions.can(core.roster, core.policy.record, owner, capability)
end

-- The relay reads the ordinary stores; tentative copies have no path back here.
function Records.visit(core, kind, at, offer, recipeStart)
    local guild = core.guild
    local function consider(owner, id, revision, observedAt, expires, active, label)
        coroutine.yield()
        if expires and expires > at and Records.allowed(core, kind, owner) then
            offer({
                kind = kind,
                owner = owner,
                id = id,
                revision = revision,
                observedAt = observedAt,
                expires = expires,
                active = active,
                label = active and label or "",
            })
        end
    end
    if kind == "A" then
        for _, row in pairs(guild.announcements or {}) do
            consider(row.owner, row.id, row.revision, row.changed, row.expires, row.state == "A", row.text)
        end
    elseif kind == "E" then
        for _, record in pairs(guild.calendar or {}) do
            local row = record.current
            consider(
                row.owner,
                row.id,
                row.revision,
                row.changed,
                row.start + row.duration * 60,
                not row.cancelled,
                row.title
            )
        end
    elseif kind == "O" then
        for _, row in pairs(guild.crafting and guild.crafting.shared or {}) do
            if not row.target then
                consider(
                    row.owner,
                    row.id,
                    row.revision,
                    row.changed,
                    addon.Order.workUntil(row),
                    addon.Order.open(row, at),
                    row.item .. ":" .. row.quantity
                )
            end
        end
    elseif kind == "G" then
        for _, row in pairs(guild.signals or {}) do
            if row.kind ~= "questing" then
                local active = addon.SignalModel.active(row, at)
                consider(
                    row.owner,
                    row.id,
                    row.revision,
                    row.changed,
                    addon.SignalModel.expires(row),
                    active,
                    active and core.groups:label(row) or ""
                )
            end
        end
    elseif kind == "R" then
        local reviewed, eligible = 0, 0
        for _, member in ipairs(core.roster.namedMembers) do
            coroutine.yield()
            local owner = member.guid
            local rows = guild.recipeExchange and guild.recipeExchange[owner]
            if rows and Records.allowed(core, kind, owner) then
                eligible = eligible + 1
                if eligible >= recipeStart then
                    for id, row in pairs(rows) do
                        local expiry = row.expires == 0 and row.changed + 90 * day or row.expires
                        consider(
                            owner,
                            id,
                            row.revision,
                            row.changed,
                            expiry,
                            addon.RecipeExchangeModel.active(row, at),
                            row.item .. ":" .. (row.kind == "W" and 1 or 2)
                        )
                    end
                    reviewed = reviewed + 1
                    if reviewed >= 8 then
                        return recipeStart + reviewed
                    end
                end
            end
        end
        return 1
    elseif kind == "C" then
        for _, record in pairs(guild.competitions or {}) do
            local row = record.event
            coroutine.yield()
            if row.hidden == false then
                local changed = record.cancelled and record.cancelled.at
                    or record.seal and record.seal.at
                    or row.created
                consider(
                    row.owner,
                    row.id,
                    1,
                    changed,
                    addon.CompetitionModel.limit(row),
                    not record.cancelled and not record.seal,
                    row.title
                )
            end
        end
    elseif kind == "F" then
        for keyID, row in pairs(guild.competitionResults or {}) do
            coroutine.yield()
            if row.hidden == false and type(row.title) == "string" then
                consider(row.owner, keyID:match(":(%x+)$"), 1, row.at, row.at + 30 * day, true, row.title)
            end
        end
    end
end
