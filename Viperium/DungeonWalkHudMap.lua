local _, addon = ...
-- The maps of the window of Seguimi: the floor of the step with the way from the
-- room of the group, the hall with its doors, the other floors, and the pages of
-- the way back after a wipe.
local colors, texts = addon.Theme.colors, addon.L.dungeonWalk
local Theme, Window = addon.Theme, addon.GuideWindow
local Walk, Guide, Return = addon.DungeonWalk, addon.DungeonGuide, addon.DungeonWalkReturn
local Hud = addon.DungeonWalkHud
local PAD = Hud.pad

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

-- Puts a drawing in the window; `choose` answers a click on a boss.
function Hud:draw(drawing, y, group, choose)
    local map = self.card.map
    local height = map:set(self.core.platform, drawing, self.inner, group, function(id)
        return self:group(id)
    end, choose)
    for _, pool in pairs(map.pools) do
        for _, token in ipairs(pool) do
            token:SetAlpha(1)
        end
    end
    map.pane:ClearAllPoints()
    map.pane:SetPoint("TOPLEFT", PAD, -y)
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

-- Whether the map shown has a way: of another floor, only the one of the boss.
function Hud:wayHere(plan)
    local step = plan.step
    return plan.page ~= nil
        or not self.floor
        or self.floor == currentFloor(plan)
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
    local step, data = plan.step, Walk.data(self.key)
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
    local wanted = {}
    for _, boss in ipairs(not step.list and step.bosses or {}) do
        wanted[boss[1]] = not self.run.done[boss[1]]
    end
    for _, token in ipairs(level.tokens) do
        if wanted[token.task or token[1]] then
            shapes[#shapes + 1] = { "ring", token[2], token[3], 82, 82, "gold" }
        end
        tokens[#tokens + 1] = token
        tied[token[1]] = token.with
    end
    local height = self:draw(
        {
            ground = level.ground,
            height = level.height,
            plan = level.plan,
            picture = picture,
            -- On a painted map the dots lie on a dark road.
            road = way and { { width = 20, points = way, tint = "dark", over = true } },
            room = plan.room,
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
    for _, pool in pairs(self.card.map.pools) do
        for _, token in ipairs(pool) do
            local id = token.group and (tied[token.group.id] or token.group.id)
            token:SetAlpha(id and self.run.done[id] and 0.3 or 1)
            token.hint = id and not ticks(step, token.group.id) and texts.bossTip or nil
        end
    end
    return height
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
    if #shown > (self.width < 300 and 3 or 4) then
        local half = math.ceil(#shown / 2)
        y = self:placeButtons(y, { unpack(shown, 1, half) }) + 4
        shown = { unpack(shown, half + 1) }
    end
    return #shown > 1 and self:placeButtons(y, shown) + 8 or y
end
