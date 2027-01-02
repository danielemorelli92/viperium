local _, addon = ...
-- Where the guide files that follow leave their texts, until Viperium reads
-- them: dungeons and raids (DungeonGuide.lua), events of the game
-- (WorldEvents.lua), classes and class quests (ClassGuide.lua and
-- ClassGuideQuests.lua). Each of those files explains its format.
local function collection()
    local entries = {}
    return {
        entries = entries,
        add = function(key, data)
            entries[key] = data
        end,
    }
end

addon.DungeonGuideContent = collection()

-- Floor plans of the dungeons, with the proportions and the directions of the
-- real ones. Everything is in pixels of the client's own map of the floor (1002 by
-- 668, the north at the top); `area` = { left, top, width, height } is the part
-- shown. A plan is a list of strokes, each drawn as a road with a border; where two
-- meet the border opens:
--   { width, x, y, x, y..., room = "name", tint = "lava" }
-- One point alone is a round room, `ring` = { x, y, radius } a round corridor. The
-- room the group is in is lit. A tint makes a ground without a border: lava and
-- the like; with `over` it lies on the roads.
local Plans = {}
addon.DungeonPlans = Plans

-- A drawing of the guides is this wide in its own units.
local units = 530

--- A drawing with such a plan; the tokens too are in pixels of the floor.
function Plans.drawing(area, ground, strokes, tokens)
    local width, height = area[3], area[4]
    local drawing = {
        area = area,
        ground = ground,
        height = units * height / width,
        shapes = {},
        plan = {},
        tokens = {},
    }
    for index, stroke in ipairs(strokes) do
        local source, points = { unpack(stroke, 2) }, {}
        if stroke.ring then
            local x, y, radius = unpack(stroke.ring)
            for step = 0, 32 do
                local angle = step * math.pi / 16
                source[#source + 1] = x + radius * math.cos(angle)
                source[#source + 1] = y + radius * math.sin(angle)
            end
        end
        for at, value in ipairs(source) do
            points[at] = at % 2 == 1 and (value - area[1]) / width or (value - area[2]) / height
        end
        drawing.plan[index] = {
            width = stroke[1] * units / width,
            points = points,
            room = stroke.room,
            tint = stroke.tint,
            over = stroke.over,
        }
    end
    for index, token in ipairs(tokens) do
        local placed = {}
        for key, value in pairs(token) do
            placed[key] = value
        end
        placed[2], placed[3] = (token[2] - area[1]) / width, (token[3] - area[2]) / height
        drawing.tokens[index] = placed
    end
    return drawing
end

--- A drawing over a painted map only (GuideMapPictures.lua), with no plan of its own.
function Plans.painted(area, tokens)
    local drawing = Plans.drawing(area, "cave", {}, tokens)
    drawing.plan = nil
    return drawing
end

--- The points x, y, x, y... of a way on such a drawing.
function Plans.path(drawing, points)
    local area, result = drawing.area, {}
    for index, value in ipairs(points) do
        result[index] = index % 2 == 1 and (value - area[1]) / area[3] or (value - area[2]) / area[4]
    end
    return result
end

--- The points of a road written as "x,y x,y ...", to end a stroke or a way:
--- { 14, points("344,519 366,514") }, with its named fields before it.
function Plans.points(text)
    local list = {}
    for number in text:gmatch("%d+") do
        list[#list + 1] = tonumber(number)
    end
    return unpack(list)
end

--- The map of a walk from such a drawing. `room` when that room stands for all of it.
function Plans.map(drawing, room)
    return setmetatable({ rooms = {}, room = room }, { __index = drawing })
end

--- Turns the ways, the signs and the way back of a walk (format in
--- WalkSunkenTemple.lua) from pixels of the floors to the fractions of their
--- maps. Every way belongs to the map of its room (`floors`) or of the step.
function Plans.place(data)
    local levels = data.levels
    local function at(entry, index, level)
        local placed = Plans.path(levels[level], { entry[index], entry[index + 1] })
        entry[index], entry[index + 1] = placed[1], placed[2]
    end
    -- Many steps share a way: it stays one table.
    local placed = {}
    local function shared(level, points)
        placed[level] = placed[level] or {}
        placed[level][points] = placed[level][points] or Plans.path(levels[level], points)
        return placed[level][points]
    end
    local function place(step, own)
        for room, points in pairs(step.path or {}) do
            step.path[room] = shared(step.floors and step.floors[room] or own, points)
        end
        for room, signs in pairs(step.signs or {}) do
            for _, sign in ipairs(signs) do
                at(sign, 2, step.floors and step.floors[room] or own)
            end
        end
    end
    for _, step in ipairs(data.steps) do
        place(step, step.level)
        for _, token in ipairs(step.close or {}) do
            at(token, 2, step.level)
        end
        for _, ramp in ipairs(step.ramps or {}) do
            at(ramp, 1, step.level)
            at(ramp, 3, step.level)
            ramp[5] = ramp[5] / levels[step.level].area[3]
        end
        if step.shut then
            place(step.shut, step.level)
        end
    end
    local back = data.back or {}
    if back.portal then
        at(back.portal, 2, back.portal[1])
    end
    for _, route in ipairs(data.routes or {}) do
        if route.portal then
            at(route.portal, 2, route.portal[1])
        end
    end
    for _, road in ipairs(back.roads or {}) do
        road[2] = Plans.path(levels[road[1]], road[2])
    end
    for _, link in ipairs(back.links or {}) do
        at(link, 2, link[1])
        at(link, 5, link[4])
    end
    for _, wall in ipairs(back.walls or {}) do
        at(wall, 2, wall[1])
    end
end
addon.WorldEventContent = collection()

local Classes = { classes = {}, order = {}, quests = {} }
addon.ClassGuideContent = Classes

-- The trinket against loss of control: one item for each faction.
Classes.insignia = { Horde = 274444, Alliance = 274445 }

--- Whether to build the guide of a class: in the game only the character's own
--- is ever shown, and the others would only take memory.
function Classes.wanted(classID)
    local own = _G.UnitClass and select(3, _G.UnitClass("player"))
    return own == nil or own == classID
end

--- Registers the guide of a class: { cover, names, spells, builds } (format in
--- ClassGuideDruid.lua).
function Classes.add(classID, data)
    data.classID = classID
    if not Classes.classes[classID] then
        Classes.order[#Classes.order + 1] = classID
    end
    Classes.classes[classID] = data
end

--- Adds builds to a registered class, from a second file.
function Classes.extend(classID, builds)
    for _, build in ipairs(builds) do
        table.insert(Classes.classes[classID].builds, build)
    end
end

--- Registers the quests of a class (format in Viperium/ClassGuideQuests.lua).
function Classes.addQuests(classID, data)
    Classes.quests[classID] = data
end

--- The step before a quest that begins from a book of Dire Maul: the same places
--- for every book, then `warn` or the one of the books of the seal.
function Classes.book(item, warn)
    return {
        {},
        "Procurati il libro",
        "Si trova dentro Dire Maul, nelle ali est, nord e ovest, ma è raro. Si vende anche: guarda prima all'asta.",
        get = item,
        parts = {
            "Dai boss: per esempio Alzzin the Wildshaper nell'ala est e Captain Kromcrush nell'ala nord.",
            "Dai Dusty Tome, i libri rossi a terra: clicca ogni libro che vedi.",
        },
        items = { { item, 1 } },
        group = "dungeon",
        pins = {
            { 1444, 64.9, 30.1, "Ingresso est" },
            { 1444, 62.6, 24.9, "Ingresso nord" },
            { 1444, 60.3, 31.4, "Ingresso ovest" },
        },
        warn = warn or "Ogni classe ha il suo libro: controlla il titolo prima di comprarlo.",
    }
end

--- What opens the library where those books go.
function Classes.libraryKey()
    return {
        item = 18249,
        count = 1,
        "Apre la biblioteca di Dire Maul. La lascia Pusillin, in Dire Maul East: basta che l'abbia uno del gruppo.",
    }
end
