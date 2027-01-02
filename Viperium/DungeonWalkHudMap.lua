local _, addon = ...
-- The maps of the window of Seguimi: the floor of the step with the way from the
-- room of the group, the hall with its doors, the other floors, and the pages of
-- the way back after a wipe.
local colors, texts = addon.Theme.colors, addon.L.dungeonWalk
local Theme, Window = addon.Theme, addon.GuideWindow
local Walk, Guide, Return = addon.DungeonWalk, addon.DungeonGuide, addon.DungeonWalkReturn
local Hud = addon.DungeonWalkHud

-- The entrance hall: from the portal or from the door the group comes out of, in
-- green, to the door to take, in gold.
local function hall(data, door, from)
    local start, goal = data.doors[from] or data.portal, data.doors[door]
    local shapes, tokens, path = addon.copy(data.shapes), addon.copy(data.doors), {}
    tokens[#tokens + 1] = data.portal
    for index = #start.path - 1, 1, -2 do
        path[#path + 1], path[#path + 2] = start.path[index], start.path[index + 1]
    end
    for _, value in ipairs(goal.path) do
        path[#path + 1] = value
    end
    shapes[#shapes + 1] = { "ring", start[2], start[3], 82, 82, "safe" }
    shapes[#shapes + 1] = { "ring", goal[2], goal[3], 82, 82, "gold" }
    local trail = { path = path, color = colors.successText }
    return { ground = data.ground, height = data.height, shapes = shapes, tokens = tokens, trail = trail }
end

-- The close view: how much of a floor it shows, in pixels of the client's map, its height
-- for its width, and the room left around the way.
local near = { width = 260, most = 450, shape = 0.72, edge = 0.14 }

-- A view as wide as `width` around { left, right, top, bottom }, in pixels: within the floor,
-- where it is larger than the view.
local function frame(area, box, width, shape)
    local wide, tall, height = area[3], area[4], width * shape
    local function start(from, to, size, whole)
        local at = (from + to - size) / 2
        return size < whole and math.max(0, math.min(whole - size, at)) or (whole - size) / 2
    end
    local x, y = start(box[1], box[2], width, wide), start(box[3], box[4], height, tall)
    return { x / wide, (x + width) / wide, y / tall, (y + height) / tall }
end

-- The part of a floor to look at: the boss and as much of the way to him as fits, from its
-- end back; `own` is the width for a step of a small floor, `shape` the height for its width
-- in a low window. Nil where the floor is hardly larger than that, or what matters is all
-- over it.
function Hud.closeUp(level, way, goals, own, shape)
    local area, least = level.area, own or near.width
    shape = shape or near.shape
    if not (area and way) or area[3] < least * 1.25 then
        return nil
    end
    local wide, tall = area[3], area[4]
    local left, right, top, bottom = math.huge, -math.huge, math.huge, -math.huge
    local function grow(x, y)
        x, y = x * wide, y * tall
        return math.min(left, x), math.max(right, x), math.min(top, y), math.max(bottom, y)
    end
    local function fits(l, r, t, b, width)
        local room = 1 - 2 * near.edge
        return r - l <= width * room and b - t <= width * shape * room
    end
    left, right, top, bottom = grow(way[#way - 1], way[#way])
    for _, goal in ipairs(goals) do
        left, right, top, bottom = grow(goal[2], goal[3])
    end
    if not fits(left, right, top, bottom, least) then
        return nil
    end
    local width = least
    for index = #way - 3, 1, -2 do
        local l, r, t, b = grow(way[index], way[index + 1])
        if not fits(l, r, t, b, least) then
            break
        end
        left, right, top, bottom = l, r, t, b
    end
    -- The whole way, where a slightly wider view has it all.
    local l, r, t, b = left, right, top, bottom
    for index = 1, #way - 1, 2 do
        l, r = math.min(l, way[index] * wide), math.max(r, way[index] * wide)
        t, b = math.min(t, way[index + 1] * tall), math.max(b, way[index + 1] * tall)
    end
    local most = own or math.min(near.most, wide * 0.8)
    if fits(l, r, t, b, most) then
        left, right, top, bottom = l, r, t, b
        local room = 1 - 2 * near.edge
        width = math.max(width, (r - l) / room, (b - t) / room / shape)
    end
    return frame(area, { left, right, top, bottom }, width, shape)
end

--- The whole way and its goal in a strip of a floor: where there is no close view and the
--- floor is too tall for the window. Nil where the way needs all the floor.
function Hud.strip(level, way, goals, shape)
    local area = level.area
    if not (area and way) then
        return nil
    end
    local wide, tall = area[3], area[4]
    local left, right, top, bottom = math.huge, -math.huge, math.huge, -math.huge
    local function grow(x, y)
        left, right = math.min(left, x * wide), math.max(right, x * wide)
        top, bottom = math.min(top, y * tall), math.max(bottom, y * tall)
    end
    for index = 1, #way - 1, 2 do
        grow(way[index], way[index + 1])
    end
    for _, goal in ipairs(goals) do
        grow(goal[2], goal[3])
    end
    -- A narrower edge before giving up.
    for _, edge in ipairs({ near.edge, near.edge / 2 }) do
        local room = 1 - 2 * edge
        local width = math.max(near.width, (right - left) / room, (bottom - top) / room / shape)
        if width <= wide then
            return frame(area, { left, right, top, bottom }, width, shape)
        end
    end
end

-- The last stretch of a way inside a view, from where it comes in.
function Hud.within(way, view)
    local function inside(x, y)
        return x >= view[1] and x <= view[2] and y >= view[3] and y <= view[4]
    end
    local part = { way[#way - 1], way[#way] }
    for index = #way - 3, 1, -2 do
        local x, y = way[index], way[index + 1]
        if inside(x, y) then
            table.insert(part, 1, y)
            table.insert(part, 1, x)
        else
            local dx, dy, share = x - part[1], y - part[2], 1
            for _, side in ipairs({
                { dx, view[1] - part[1], view[2] - part[1] },
                { dy, view[3] - part[2], view[4] - part[2] },
            }) do
                if side[1] ~= 0 then
                    share = math.min(share, math.max(side[2] / side[1], side[3] / side[1]))
                end
            end
            table.insert(part, 1, part[2] + dy * share)
            table.insert(part, 1, part[2] + dx * share)
            break
        end
    end
    return part
end

-- A level as seen in a view: the same drawing, larger, with what stands in it.
local function enlarge(level, view)
    local wide, tall = view[2] - view[1], view[4] - view[3]
    local function move(points)
        local moved = {}
        for index, value in ipairs(points) do
            moved[index] = index % 2 == 1 and (value - view[1]) / wide or (value - view[3]) / tall
        end
        return moved
    end
    local function placed(list)
        local kept = {}
        for _, row in ipairs(list) do
            local x, y = (row[2] - view[1]) / wide, (row[3] - view[3]) / tall
            if x > 0.03 and x < 0.97 and y > 0.03 and y < 0.97 then
                local copy = addon.copy(row)
                copy[2], copy[3] = x, y
                kept[#kept + 1] = copy
            end
        end
        return kept
    end
    local plan = level.plan and {}
    for index, stroke in ipairs(level.plan or {}) do
        plan[index] = setmetatable(
            { points = move(stroke.points), width = stroke.width / wide },
            { __index = stroke }
        )
    end
    return move, placed, plan
end

-- A ramp as a ladder, from its foot to its top, in the units of a close drawing: { x, y, x, y,
-- its width as a share of the floor }.
local function ladder(ramp, move, wide, height)
    local points = move and move({ unpack(ramp, 1, 4) }) or ramp
    local x1, y1, x2, y2 = points[1] * 530, points[2] * height, points[3] * 530, points[4] * height
    local long = math.max(1, math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2))
    local half = ramp[5] / wide * 530 / 2
    local sideX, sideY = -(y2 - y1) / long * half, (x2 - x1) / long * half
    local strokes = {}
    local function bar(ax, ay, bx, by)
        strokes[#strokes + 1] = {
            width = 5,
            points = { ax / 530, ay / height, bx / 530, by / height },
            tint = "gold",
            over = true,
        }
    end
    bar(x1 + sideX, y1 + sideY, x2 + sideX, y2 + sideY)
    bar(x1 - sideX, y1 - sideY, x2 - sideX, y2 - sideY)
    local count = math.max(2, math.floor(long / 22))
    for step = 0, count do
        local x, y = x1 + (x2 - x1) * step / count, y1 + (y2 - y1) * step / count
        bar(x + sideX, y + sideY, x - sideX, y - sideY)
    end
    return strokes
end

-- The part of a picture behind a view: its shares are of the sides of the picture.
local function partOf(picture, view)
    local first = picture.map and 1 or 2
    local left, right, top, bottom = unpack(picture, first, first + 3)
    local part = addon.copy(picture)
    part[first], part[first + 1] = left + (right - left) * view[1], left + (right - left) * view[2]
    part[first + 2], part[first + 3] = top + (bottom - top) * view[3], top + (bottom - top) * view[4]
    return part
end

-- On a very small map only the start and the goal keep their names. The entrance hall has no
-- boss to reach: there the goal is the door at the end of the way.
function Hud.sparse(drawing)
    local path, goals, tokens = drawing.trail.path, drawing.goals or {}, {}
    local function at(token, index)
        return math.abs(token[2] - path[index]) < 0.08 and math.abs(token[3] - path[index + 1]) < 0.08
    end
    for index, token in ipairs(drawing.tokens) do
        tokens[index] = token
        if not at(token, 1) and not at(token, #path - 1) and not goals[token.task or token[1]] then
            tokens[index] = addon.copy(token)
            tokens[index].text = nil
        end
    end
    return setmetatable({ tokens = tokens }, { __index = drawing })
end

-- How far a point is from a way, as a share of the drawing.
local function away(x, y, way)
    local least = math.huge
    for index = 1, #way - 3, 2 do
        local x1, y1, dx, dy =
            way[index], way[index + 1], way[index + 2] - way[index], way[index + 3] - way[index + 1]
        local long = dx * dx + dy * dy
        local part = long > 0 and math.max(0, math.min(1, ((x - x1) * dx + (y - y1) * dy) / long)) or 0
        least = math.min(least, (x - x1 - dx * part) ^ 2 + (y - y1 - dy * part) ^ 2)
    end
    return math.sqrt(least)
end

-- Puts a drawing in the window; `choose` answers a click on a boss.
function Hud:draw(drawing, y, group, choose)
    local map, width = self.card.map, self.inner
    -- Within the height left for it the whole drawing is smaller, in the middle.
    local natural = (drawing.height or 260) * math.min(1.35, width / 530)
    if self.mapLimit and natural > self.mapLimit then
        width = math.max(40, math.floor(width * self.mapLimit / natural))
    end
    if width < 180 and drawing.trail then
        drawing = Hud.sparse(drawing)
    end
    local height = map:set(self.core.platform, drawing, width, group, function(id)
        return self:group(id)
    end, choose)
    for _, pool in pairs(map.pools) do
        for _, token in ipairs(pool) do
            token:SetAlpha(1)
        end
    end
    map.pane:ClearAllPoints()
    map.pane:SetPoint("TOPLEFT", self.left + math.floor((self.inner - width) / 2), -y)
    map.pane:Show()
    return height + 8
end

local function currentFloor(plan)
    local step = plan.step
    if plan.page then
        return plan.page.level
    end
    return step.floors and step.floors[plan.room] or step.level
end

-- Whether a click on a boss of the map marks it as dead.
local function ticks(step, creature)
    for _, boss in ipairs(step.list and step.bosses or {}) do
        if boss[1] == creature then
            return true
        end
    end
    return false
end

-- On a road, whether the map asked for is that of the step at its end.
function Hud:beyond(plan)
    return plan.to ~= nil and self.floor == plan.to.level and self.floor ~= currentFloor(plan)
end

-- Whether the map shown has a way: of another floor, only the one of the boss.
function Hud:wayHere(plan)
    local step = plan.step
    return plan.page ~= nil
        or not self.floor
        or self.floor == currentFloor(plan)
        or self:beyond(plan)
        or step.floors ~= nil and self.floor == (step.stay and step.floors[step.stay] or step.level)
end

-- The whole dungeon, over the ways to choose from.
function Hud:overview(y)
    local data = Walk.data(self.key)
    return data.overview and y + self:draw(data.levels[data.overview], y) or y
end

-- The map of a level: the room in green, the way from it, the boss of the step
-- with a gold ring, the dead ones faded. In the entrance hall, its doors.
function Hud:drawMap(plan, y)
    local step, data = self:beyond(plan) and plan.to or plan.step, Walk.data(self.key)
    if plan.door and not self.floor then
        return self:draw(hall(data.entrance, plan.door, plan.from), y)
    end
    local floor = currentFloor(plan)
    local level, room = data.levels[self.floor or floor], plan.room
    if self.floor and self.floor ~= floor then
        room = level.room
    end
    local shapes, tokens, tied = addon.copy(level.shapes), {}, {}
    local here = level.rooms[plan.room]
    if here then
        shapes[#shapes + 1] = { "ring", here[1], here[2], here[3], here[4], "safe" }
    end
    local page, way = plan.page, nil
    if page then
        way = page.path
        shapes[#shapes + 1] = { "ring", page.path[1], page.path[2], 58, 58, "safe" }
        if page.next then
            local path = page.path
            shapes[#shapes + 1] = { "ring", path[#path - 1], path[#path], 58, 58, "gold" }
        end
    elseif self:wayHere(plan) then
        local signs
        way, signs = Walk.lines(step, room or 1, self.floor or floor)
        for _, sign in ipairs(signs) do
            shapes[#shapes + 1] = sign
        end
    end
    -- A painted map has no lit room: a ring says where the way starts.
    local picture = addon.DungeonGuideDiagram.picture(self.core.platform, level)
    if picture and way and not page then
        shapes[#shapes + 1] = { "ring", way[1], way[2], 58, 58, "safe" }
    end
    local wanted, goals = {}, {}
    for _, boss in ipairs(not step.list and step.bosses or {}) do
        wanted[boss[1]] = not self.run.done[boss[1]]
    end
    local absent = Walk.absent(self.run, self.active)
    for _, token in ipairs(level.tokens) do
        if wanted[token.task or token[1]] then
            shapes[#shapes + 1] = { "ring", token[2], token[3], 82, 82, "gold" }
            goals[#goals + 1] = token
        end
        -- Stairs that are not on the way would only look like a turn to take.
        local aside = way and (token.turn or token[1] == "stairs") and away(token[2], token[3], way) > 0.08
        if not aside and not absent[token.task or token[1]] then
            tokens[#tokens + 1] = token
        end
        tied[token[1]] = token.with
    end
    local height, plans = level.height, level.plan
    local move, across = nil, 1
    local shape = self.mapLimit and math.max(0.42, math.min(near.shape, self.mapLimit / self.inner))
        or near.shape
    local view = not page and Hud.closeUp(level, way, goals, step.zoom, shape)
    if not view and self.mapLimit and height * self.inner / 530 > self.mapLimit then
        view = Hud.strip(level, way, goals, shape)
    end
    if view and not self:saved().whole then
        local placed
        move, placed, plans = enlarge(level, view)
        for _, token in ipairs(step.close or {}) do
            tokens[#tokens + 1] = token
        end
        shapes, tokens, way = placed(shapes), placed(tokens), move(Hud.within(way, view))
        picture = picture and partOf(picture, view)
        height = 530 * shape
        across = view[2] - view[1]
    end
    local ramp = {}
    for _, row in ipairs(way and not page and (self.floor or floor) == step.level and step.ramps or {}) do
        for _, stroke in ipairs(ladder(row, move, across, height)) do
            ramp[#ramp + 1] = stroke
        end
    end
    if plans and #ramp > 0 then
        plans = { unpack(plans) }
        for _, stroke in ipairs(ramp) do
            plans[#plans + 1] = stroke
        end
    end
    -- On a painted map the dots lie on a dark road.
    local road = way and { { width = 20, points = way, tint = "dark" }, unpack(ramp) }
    local corner = view and addon.DungeonGuideDiagram.corner(way, tokens) or nil
    height = self:draw(
        {
            ground = level.ground,
            height = height,
            plan = plans,
            picture = picture,
            road = road,
            -- Where to say that the north is up, away from the sign of the view.
            north = level.area and addon.DungeonGuideDiagram.corner(way or {}, tokens, corner),
            room = plan.room,
            goals = wanted,
            shapes = shapes,
            tokens = tokens,
            trail = way and {
                path = way,
                color = (level.plan or picture) and colors.goldBright or colors.successText,
            },
        },
        y,
        nil,
        function(group)
            if ticks(step, group.id) then
                self:tick({ group.id })
            elseif Guide.boss(self.key, group.id) then
                self.view = group.id
                self:refresh()
            end
        end
    )
    if view then
        self:viewButton(corner)
    end
    for _, pool in pairs(self.card.map.pools) do
        for _, token in ipairs(pool) do
            local id = token.group and (tied[token.group.id] or token.group.id)
            token:SetAlpha(id and self.run.done[id] and 0.3 or 1)
            token.hint = id and not ticks(step, token.group.id) and texts.bossTip or nil
        end
    end
    return height
end

-- The sign over a corner of the map: from the close view to the whole floor and back.
function Hud:viewButton(corner)
    local card = self.card
    local control = card.view
    if not control then
        control = Hud.button(card, "", texts.viewTip, function()
            local saved = self:saved()
            saved.whole = not saved.whole or nil
            self:refresh()
        end)
        control:SetFrameLevel((card.map.pane:GetFrameLevel() or 1) + 12)
        card.view = control
    end
    Theme.setText(control.label, self:saved().whole and texts.nearView or texts.wholeView)
    control:SetWidth(math.ceil(control.label:GetStringWidth()) + 16)
    control:ClearAllPoints()
    control:SetPoint(
        corner[1],
        card.map.pane,
        corner[1],
        corner[2] == 1 and -4 or 4,
        corner[3] == 1 and 4 or -4
    )
    control:Show()
end

-- After a wipe: the maps from the entrance to the step, in order, the one shown
-- in evidence.
function Hud:pageButtons(plan, y)
    local card, shown = self.card, {}
    for index, page in ipairs(#plan.pages > 1 and plan.pages or {}) do
        local control = card.pages[index]
        if not control then
            control = Hud.button(card, "", texts.pageTip, function()
                self:turn(index)
            end)
            card.pages[index] = control
        end
        Theme.setText(control.label, ("%d · %s"):format(index, page.name or texts.stretch))
        Window.styleTab(control, page == plan.page)
        shown[index] = control
    end
    while #shown > 3 do
        local rows = math.ceil(#shown / 3)
        local width = math.ceil(#shown / rows)
        y = self:placeButtons(y, { unpack(shown, 1, width) }) + 4
        shown = { unpack(shown, width + 1) }
    end
    return #shown > 0 and self:placeButtons(y, shown) + 8 or y
end

-- The pages of the way from the entrance to a step, kept until something that they
-- depend on changes.
function Hud:pagesTo(step)
    local key = table.concat({ self.key, self.run.route or "", step.id, self.own }, "|")
    for creature in pairs(self.run.done) do
        key = key .. "|" .. creature
    end
    if self.pagesKey ~= key then
        self.pagesKey = key
        self.pages = Return.pages(self.run, step, self.active, self.held)
    end
    return self.pages
end

-- After a wipe: the pages of the way back and the one to show. Over once in the
-- room of the step.
function Hud:wayBack(plan)
    local back = self.run.back
    if not back or not plan.step then
        return
    end
    local pages = self:pagesTo(plan.step)
    -- The first room is that of the portal, even with the name of the boss's one.
    local moved = self.pagesRoom ~= nil and self.pagesRoom ~= self.room
    if not pages or plan.arrived and moved then
        self.run.back = nil
        return
    end
    if self.pagesRoom ~= self.room then
        self.pagesRoom = self.room
        back.page = Return.page(self.run, pages, back.page, self.room, plan.step)
    end
    plan.pages = pages
    plan.page = pages[math.min(back.page, #pages)]
    plan.last = plan.page == pages[#pages]
    plan.way = plan.page.way
        or plan.page.next and texts.onward:format(plan.page.next)
        or texts.upTo:format(plan.page.goal)
    plan.door, plan.strategy, plan.below, plan.asides = nil, false, false, {}
end

-- The floors of the dungeon, the one on the map in evidence.
function Hud:floorButtons(plan, y)
    local card, shown = self.card, {}
    local list = Walk.data(self.key).floors or {}
    local current = plan.door and "hall" or currentFloor(plan)
    for index = plan.door and 0 or 1, #list do
        local id, slot = index == 0 and "hall" or list[index][1], #shown + 1
        local control = card.floors[slot]
        if not control then
            control = Hud.button(card, "", texts.floorTip, function() end)
            card.floors[slot] = control
        end
        Theme.setText(control.label, index == 0 and texts.hall or list[index][2])
        Window.styleTab(control, (self.floor or current) == id)
        control:SetScript("OnClick", function()
            self.floor = id ~= current and id or nil
            self:refresh()
        end)
        shown[slot] = control
    end
    -- More than four do not fit in one line, in a narrow window more than three.
    if #shown > (self.inner < 276 and 3 or 4) then
        local half = math.ceil(#shown / 2)
        y = self:placeButtons(y, { unpack(shown, 1, half) }) + 4
        shown = { unpack(shown, half + 1) }
    end
    return #shown > 1 and self:placeButtons(y, shown) + 8 or y
end
