local _, addon = ...
local texts = addon.L.tours
-- What the page and the window of a round say of a stop, of a zone and of the
-- quests better left where they are.
local Words = {}
addon.QuestTourWords = Words

local SIGNS = {
    hand = "Interface\\GossipFrame\\ActiveQuestIcon",
    take = "Interface\\GossipFrame\\AvailableQuestIcon",
}
local display = addon.Widgets.display

--- Why a quest is better left to who gives it, in two or three words.
function Words.reason(platform, mission)
    local words = texts.against
    if mission.reason == "poor" then
        return words.poor:format(math.floor((mission.share or 0.1) * 100 + 0.5))
    elseif mission.reason == "away" then
        local zone = mission.zone and addon.NameCatalog.zoneName(platform, mission.zone)
        return zone and words.away:format(display(zone)) or words.awayUnknown
    end
    return words[mission.reason]
end

--- The way to a zone as words, what to take now first: { lead?, text, muted? }.
function Words.way(platform, way)
    local rows = {}
    if way.flying then
        return { { text = texts.flying } }
    end
    for index, leg in ipairs(way.legs or {}) do
        if leg.kind ~= "walk" then
            rows[#rows + 1] = { lead = texts.by[leg.kind], text = display(leg.to.town or leg.to.place) }
            if index == 1 then
                local from = leg.from
                local zone = addon.NameCatalog.zoneName(platform, from.map) or from.town
                rows[#rows + 1] = {
                    text = from.npc and texts.from.flight:format(display(from.npc), display(zone))
                        or texts.from[leg.kind]:format(display(from.place)),
                    muted = true,
                }
            end
        end
    end
    if not rows[1] then
        rows[1] = { text = texts.ride }
    end
    return rows
end

--- The quests offered at a stop that are better left there.
function Words.refusedAt(round, stop)
    local rows = {}
    if not stop.field and not stop.zone then
        for _, mission in ipairs(round.row.refused or {}) do
            local place = addon.QuestTourPlan.person(mission.id, "start", round.zone)
            if
                mission.name
                and place
                and place.map == round.zone
                and place.x
                and addon.QuestRoute.distance(place, stop) <= addon.QuestRoute.people * 1.5
            then
                rows[#rows + 1] = mission
            end
        end
    end
    return rows
end

--- The lines of a stop as words: { sign?, lead?, text, count? }. Many quests of
--- a kind are only counted.
function Words.words(stop, limit)
    local byKind, rows = {}, {}
    for _, line in ipairs(stop.lines) do
        byKind[line.kind] = byKind[line.kind] or {}
        table.insert(byKind[line.kind], line)
    end
    for _, kind in ipairs({ "hand", "take", "work" }) do
        local lines = byKind[kind] or {}
        if kind ~= "work" and #lines > 1 and #stop.lines > limit then
            rows[#rows + 1] =
                { kind = kind, sign = SIGNS[kind], text = texts.many:format(texts[kind], #lines) }
        else
            for index, line in ipairs(lines) do
                if kind == "work" and index > 3 then
                    break
                end
                rows[#rows + 1] = {
                    kind = kind,
                    sign = SIGNS[kind],
                    lead = kind ~= "work" and texts[kind] or nil,
                    text = display(line.name),
                    count = line.count,
                }
            end
        end
    end
    return rows
end

--- The piece that a quest of this stop leads to, and where it is given.
function Words.prize(round, stop)
    for _, line in ipairs(stop.lines) do
        if line.mission.piece then
            for _, other in ipairs(round.stops) do
                for _, row in ipairs(other.lines) do
                    if row.kind == "hand" and row.quest == line.quest then
                        return line.mission.piece, other.number, other == stop
                    end
                end
            end
        end
    end
end
--- What a zone holds: "1 da consegnare, 3 da fare".
function Words.counts(row)
    local counts, parts = { ready = 0, active = 0, offered = 0 }, {}
    for _, mission in ipairs(row.missions) do
        local kind = mission.offered and "offered" or mission.ready and "ready" or "active"
        counts[kind] = counts[kind] + 1
    end
    for _, kind in ipairs({ "ready", "active", "offered" }) do
        if counts[kind] > 0 then
            parts[#parts + 1] = texts.counts[kind]:format(counts[kind])
        end
    end
    return table.concat(parts, ", ")
end
