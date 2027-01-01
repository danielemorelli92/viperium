local _, addon = ...
local L = addon.L

-- What the administrator reads and takes out of the game: the differences the
-- addon found between its data and the game, as rows of the page and as a text
-- to correct the published data with.
local List = {}
addon.ReportList = List

List.partSize = 12000 -- characters of one part of the text

local function place(core, row)
    return addon.DataCheck.point(core, row.map, row.x / 10, row.y / 10)
end

local function coordinates(map, x, y)
    return ("%d %.1f %.1f"):format(map, x, y)
end

local function line(...)
    -- Not a bar: the client may read it as the start of a colour or a link.
    return table.concat({ ... }, " ~ ")
end

-- { published, seen } to read, { published, seen } to correct with and what is
-- wrong: "moved" (somebody the data has, elsewhere), "another" (somebody or
-- something the data does not have here) or "unlisted" (the data has nothing).
local describe = {}

function describe.start(core, row, id)
    local known, published, why = {}, {}, nil
    for index, one in ipairs(addon.DataReports.published(id, row.kind)) do
        local point = addon.DataCheck.point(core, one.map, one.x, one.y)
        known[index] = one.npc and L.reportNamed:format(addon.GameNames.npc(one.npc), point) or point
        published[index] = coordinates(one.map, one.x, one.y) .. (one.npc and " " .. one.npc or "")
        why = (why == "moved" or one.npc == row.text) and "moved" or "another"
    end
    return why and table.concat(known, "; "),
        L.reportNamed:format(addon.GameNames.npc(row.text), place(core, row)),
        why and table.concat(published, ", "),
        coordinates(row.map, row.x / 10, row.y / 10),
        why or "unlisted"
end
describe.finish = describe.start

function describe.loot(_, row, id)
    local names, bosses, ids = {}, {}, addon.DataWatch.droppedBy(id)
    for index, creature in ipairs(ids) do
        local name = addon.DataWatch.boss(creature).name
        names[index], bosses[index] = addon.GameNames.npc(name), creature .. " " .. name
    end
    return ids[1] and table.concat(names, ", "),
        addon.GameNames.npc(row.text),
        ids[1] and table.concat(bosses, ", "),
        tostring(row.npc),
        ids[1] and "another" or "unlisted"
end

function describe.gain(_, row, id)
    local published = addon.DataWatch.gains(id)[row.npc].gain
    return L.reportGain:format(published, row.text),
        L.reportGain:format(row.amount, row.text),
        tostring(published),
        tostring(row.amount)
end

function describe.stock(_, row)
    return L.reportSold:format(addon.GameNames.npc(row.text)), L.reportNotSold, "sold", "missing"
end

--- A refusal of the client in words.
function List.blocked(method, event, page, after, gamepad)
    return L.blockedDetail[event == "marked" and "marked" or "refused"]:format(
        L.blockedActions[after] or L.blockedActions.none,
        method,
        page,
        gamepad and L.blockedGamepad or L.blockedMouse
    )
end

function describe.blocked(_, row)
    local event, method, page, after = row.text:match("^(%S+) (%S+) (%S+) (%S+)")
    return nil,
        List.blocked(method or row.text, event, page or "?", after, row.npc % 4 >= 2),
        nil,
        tostring(row.amount),
        "refused"
end

-- What single members saw, each thing once.
local function reports(core, result)
    for _, row in ipairs(core.dataReports:list()) do
        addon.breathe()
        local known, seen, published, value, why =
            describe[row.kind](core, row, tonumber(row.subject:match("%d+")))
        local members = addon.count(row.seen)
        result[#result + 1] = {
            keys = { row.id },
            title = L.reportTitle:format(
                addon.DataSubjects.label(core, row.subject),
                L.reportKinds[row.kind]
            ),
            detail = known and L.reportCompared:format(known, seen)
                or row.kind == "blocked" and seen
                or L.reportUnlisted:format(seen),
            meta = (members == 1 and L.reportMember or L.reportMembers):format(members),
            line = line(
                "S",
                row.kind,
                row.subject,
                "why=" .. (why or "value"),
                "published=" .. (published or "none"),
                "seen=" .. value,
                (row.kind == "gain" and "faction=" or "npc=") .. row.npc,
                "name=" .. row.text,
                "members=" .. members
            ),
        }
    end
end

--- Every difference: { keys, title, detail, meta, line }.
function List.rows(core)
    local result = {}
    reports(core, result)
    local inbox = core.dataReports:inbox()
    for _, row in ipairs(addon.DataCheck.rows(core)) do
        addon.breathe()
        -- The places of a zone are taken out one by one: only new ones come back.
        if row.keys or not (inbox and inbox.done[row.key]) then
            local subject = addon.DataSubjects.label(core, row.subject)
            local about = row.source and L.reportGives:format(subject, addon.GameNames.npc(row.source))
                or row.place and L.reportAt:format(
                    subject,
                    addon.DataSubjects.label(core, "zone:" .. row.place)
                )
                or subject
            local names, fields = {}, { "S", row.kind, row.subject }
            for name in pairs(row.raw) do
                names[#names + 1] = name
            end
            table.sort(names)
            for _, name in ipairs(names) do
                fields[#fields + 1] = name .. "=" .. row.raw[name]
            end
            result[#result + 1] = {
                keys = row.keys or { row.key },
                title = L.reportTitle:format(about, L.reportKinds[row.kind]),
                detail = row.published and L.reportCompared:format(row.published, row.seen) or row.seen,
                meta = row.note,
                line = line(unpack(fields)),
            }
        end
    end
    return result
end

--- The text to copy, in parts, for these rows. It names no member.
function List.export(core, rows)
    local build = core.build or {}
    local at = core.platform:serverTime()
    local head = line(
        "VIPERIUM DATA 2",
        addon.version,
        ("%s %s"):format(build.version or "?", build.build or "?"),
        at and addon.CalendarDate.formatRome(at) or "?",
        #rows .. " rows"
    )
    local parts, size = { {} }, 0
    for _, row in ipairs(rows) do
        local text = row.line
        if size > 0 and size + #text > List.partSize then
            parts[#parts + 1], size = {}, 0
        end
        table.insert(parts[#parts], text)
        size = size + #text + 1
    end
    for index, part in ipairs(parts) do
        parts[index] = head .. " ~ part " .. index .. "/" .. #parts .. "\n" .. table.concat(part, "\n")
    end
    return parts
end
