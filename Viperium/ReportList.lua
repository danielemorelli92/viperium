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

-- The quests that members saw elsewhere: one row for each quest and side.
local function quests(core, result)
    local byKey = {}
    for _, entry in ipairs(core.dataReports:list()) do
        local row = entry.row
        local group = byKey[row.subject .. row.kind]
        if group then
            group.keys[#group.keys + 1] = entry.key
            group.members = group.members + 1
        else
            group = { keys = { entry.key }, members = 1, row = row }
            byKey[row.subject .. row.kind], result[#result + 1] = group, group
        end
    end
    for _, group in ipairs(result) do
        local row = group.row
        local published = addon.DataReports.published(tonumber(row.subject:match("%d+")), row.kind)
        group.title =
            L.reportTitle:format(addon.DataSubjects.label(core, row.subject), L.reportKinds[row.kind])
        group.detail = published
                and L.reportCompared:format(
                    addon.DataCheck.point(core, published.map, published.x, published.y),
                    L.reportNamed:format(row.text, place(core, row))
                )
            or L.reportUnlisted:format(L.reportNamed:format(row.text, place(core, row)))
        group.meta = (group.members == 1 and L.reportMember or L.reportMembers):format(group.members)
        group.line = line(
            "S",
            row.kind,
            row.subject,
            "published=" .. (published and coordinates(published.map, published.x, published.y) or "none"),
            "seen=" .. coordinates(row.map, row.x / 10, row.y / 10),
            "npc=" .. row.npc,
            "name=" .. row.text,
            "members=" .. group.members
        )
    end
end

--- Every difference: { keys, title, detail, meta, line }.
function List.rows(core)
    local result = {}
    quests(core, result)
    local inbox = core.dataReports:inbox()
    for _, row in ipairs(addon.DataCheck.rows(core)) do
        if not (inbox and inbox.done[row.key]) then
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
                keys = { row.key },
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
        "VIPERIUM DATA 1",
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
