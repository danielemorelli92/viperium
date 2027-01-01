local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Catalogue, Model, Guide = addon.DungeonCatalogue, addon.DungeonLootModel, addon.DungeonGuide
local Portrait, Head, Route = addon.BossPortrait, addon.DungeonHead, addon.DungeonRoute
local Diagram, Ways = addon.DungeonGuideDiagram, addon.DungeonMapWays
-- Dungeon › a dungeon › a boss: how to clear it. One stop of the way through
-- at a time over the whole page: what to do on the left, starting from the role
-- of the player; on the right the positions drawn from above and the abilities,
-- each with what to do.
local View = {}
View.__index = View
addon.DungeonGuideView = View

local wideWidth = 760

--- go: the navigation between the pages of a dungeon (UI.dungeonPages).
function View.new(core, frame, heading, go)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local self = setmetatable({ core = core, pane = pane, go = go, routes = {} }, View)
    self.head = Head.new(pane, "guide", function()
        go.loot(self.key, self.chosen.group)
    end, function(step)
        self:choose(self:neighbour(step))
    end)
    self.walk = Theme.actionButton(self.head.frame, "primary", L.dungeonWalk.open, 130, function()
        go.walk(self.key)
    end, 34)
    Theme.hint(self.walk, L.dungeonWalk.openTip)
    self.body = CreateFrame("Frame", nil, pane)
    self.body:SetPoint("BOTTOMRIGHT", 0, 0)
    self.scroll = Widgets.scrollFrame(self.body)
    self.blocks = addon.GuideBlocks.new(core, self.scroll.content)
    pane:HookScript("OnSizeChanged", function(_, width, height)
        self:arrange(width, height)
    end)
    return self
end

--- The path shown in the bar: the dungeon and the stop on screen.
function View:shellPath()
    if not self.key then
        return nil
    end
    return Head.path(self.core.platform, self.go, self.key, {
        text = self.chosen.name,
        menu = function()
            local rows = {}
            for _, stop in ipairs(self.stops) do
                rows[#rows + 1] = {
                    text = stop.name,
                    info = stop.kind == "boss" and Route.about(stop) or nil,
                    selected = stop == self.chosen,
                    open = function()
                        self:choose(stop)
                    end,
                }
            end
            return rows
        end,
    })
end

--- Opens a dungeon on one of its encounters, on the first ("boss"), on its enemies
--- ("mobs") or on the way through.
function View:open(key, group)
    if not Catalogue.lootGroups(key) then
        return
    end
    self.key, Catalogue.chosen = key, key
    Portrait.stock(self.core, key)
    self.guide = Guide.get(key)
    self:readWays()
    self.stops, self.count = Route.stops(key)
    self.chosen = self.stops[1]
    for _, stop in ipairs(self.stops) do
        if group and (stop.group == group or stop.kind == group) then
            self.chosen = stop
            break
        end
    end
    self:choose(self.chosen)
end

function View:neighbour(step)
    for index, stop in ipairs(self.stops) do
        if stop == self.chosen then
            return self.stops[(index + step - 1) % #self.stops + 1]
        end
    end
end

function View:choose(stop)
    self.chosen = stop
    self.scroll:SetVerticalScroll(0)
    self:layoutPage()
    if self.onTab then
        self.onTab()
    end
end

function View:arrange(width, height)
    width, height = width or self.pane:GetWidth() or 0, height or self.pane:GetHeight() or 0
    if width <= 0 or (self.width == width and self.height == height) then
        return
    end
    self.width, self.height = width, height
    self:layoutPage()
end

-- The encounter with this ID, for the drawings.
function View:source(id)
    for _, stop in ipairs(self.stops) do
        if stop.group and stop.group.id == id then
            return stop.group, stop
        end
    end
end

function View:drawing(drawing, group)
    self.blocks:drawing(drawing, group, function(id)
        return (self:source(id))
    end, group == nil and function(source)
        self:choose(select(2, self:source(source.id)))
    end or nil)
end

-- Words on the left and the drawing on the right; a small window puts the
-- drawing after the words.
function View:beside(words, picture, share)
    if self.wide then
        self.blocks:split(share or 0.46, 28, words, picture)
    else
        words()
        picture()
    end
end

-- Two lists side by side when both have something to say.
function View:pair(first, second)
    if first and second and self.wide then
        self.blocks:split(0.5, 28, first, second)
    else
        for _, part in ipairs({ first or false, second or false }) do
            if part then
                part()
            end
        end
    end
end

-- The quests and the keys of the player, for the maps; whether something changed.
function View:readWays()
    if not (self.key and Ways.offered(self.key)) then
        self.active = nil
        return false
    end
    local before = self.sign
    self.active, self.held, self.counts, self.sign = Ways.read(self.core, self.key)
    return before ~= self.sign
end

-- The way through shown on the maps: the one last chosen here, or the first.
function View:route()
    local routes = addon.DungeonWalk.data(self.key).routes
    return routes and (self.routes[self.key] or routes[1].id), routes
end

function View:questName(id)
    local data = Catalogue.quest(id) or addon.DungeonData.steps[id]
    return Widgets.display(
        addon.NameCatalog.questName(self.core.platform, id) or addon.GameNames.quest(id, data.name)
    )
end

-- What each way gives, leaves out and costs, and what it does for the player.
function View:routeCards(routes)
    local texts, notes, cards = L.dungeonMap.ways, addon.DungeonMapMarks[self.key].routes or {}, {}
    for index, route in ipairs(routes) do
        local note, rows = notes[route.id] or {}, {}
        rows[1] = { texts.gives, note.gives or route.about }
        rows[2] = { texts.skips, note.skips or texts.nothing }
        rows[3] = note.suits and { texts.suits, note.suits } or nil
        local on, out = Ways.missions(self.key, route.id, self.active)
        if #on + #out > 0 then
            local names = {}
            for position, id in ipairs(out) do
                names[position] = self:questName(id)
            end
            rows[#rows + 1] = {
                texts.quests,
                #out == 0 and texts.all or texts.some:format(#on, #on + #out, table.concat(names, ", ")),
                Diagram.questColor,
            }
        end
        local mine = route.item and self.held[route.item] and route.itemText
        if mine then
            rows[#rows + 1] = { texts.you, mine, colors.success }
        end
        cards[index] = { id = route.id, name = route.name, time = note.time, rows = rows }
    end
    return cards
end

-- The road and the quests of a map, the quests with their words.
function View:waysOf(drawing)
    local ways = self.active and drawing and Ways.of(self.key, drawing, self:route(), self.active, self.held)
    for _, quest in ipairs(ways and ways.quests or {}) do
        quest.title = self:questName(quest.id)
        quest.about = quest.text:gsub("^%l", string.upper)
        quest.count = quest.kind == "work" and self.counts[quest.id] or nil
    end
    return ways or nil
end

-- The quests of a map, each in one row with all that it asks there.
local function listed(quests)
    local rows, byID = {}, {}
    for _, quest in ipairs(quests) do
        local row = byID[quest.id]
        if row then
            row.about = row.about .. "\n" .. quest.about
        else
            row = setmetatable({ about = quest.about }, { __index = quest })
            byID[quest.id], rows[#rows + 1] = row, row
        end
    end
    return rows
end

function View:layoutOverview()
    local blocks, guide = self.blocks, self.guide
    if guide.about then
        blocks:text(guide.about)
    end
    if self.active then
        local chosen, routes = self:route()
        if routes then
            blocks:title(L.dungeonMap.route)
            blocks:ways(self:routeCards(routes), chosen, self.wide and 2 or 1, function(id)
                self.routes[self.key] = id
                self:layoutPage()
            end)
        end
    end
    local parts, route = guide.parts or {}, guide.route
    if self.active and #parts == 0 then
        -- The way through in words beside the first map.
        parts, route = Ways.maps(self.key), {}
    end
    local function steps()
        blocks:title(L.dungeonGuideRoute)
        for index, step in ipairs(guide.route) do
            blocks:step(step, index)
        end
    end
    for position, part in ipairs(parts) do
        local ways = self:waysOf(part.draw)
        if part[1] then
            blocks:title(part[1])
        end
        self:beside(function()
            for index, step in ipairs(part) do
                if index > 1 then
                    -- On the map the numbers are the order of the stops.
                    blocks:step(step, not ways and index - 1 or nil)
                end
            end
            if position == 1 and route ~= guide.route then
                steps()
            end
            if ways and #ways.quests > 0 then
                blocks:title(L.dungeonMap.quests)
                for _, quest in ipairs(listed(ways.quests)) do
                    blocks:quest(quest, function()
                        self.go.quests(self.key, quest.id)
                    end)
                end
            end
        end, function()
            local own = { ways = ways, walk = parts ~= guide.parts and #parts > 0 or nil }
            self:drawing(ways and setmetatable(own, { __index = part.draw }) or part.draw)
            if ways then
                blocks:legend(ways)
            end
        end)
    end
    self:pair(#route > 0 and steps, #guide.tips > 0 and function()
        blocks:title(L.dungeonGuideTips)
        for _, tip in ipairs(guide.tips) do
            blocks:step(tip, nil, "watch")
        end
    end)
    blocks:text(L.dungeonGuideSource, true)
end

-- Key of the texts, glyph, color and bit of the role (SignalModel.hasRole).
local roles = {
    { "tank", "tank", "TANK", 1 },
    { "healer", "heal", "HEALER", 2 },
    { "damage", "melee", "DAMAGER", 4 },
}

-- What each role does against a boss: the player's own and the others. All in
-- the second list when the role is not known.
function View:readRoles(boss)
    local mine, others = {}, {}
    local offered = self.core.groups and self.core.groups:myRoles() or 0
    for index, role in ipairs(roles) do
        local list = addon.SignalModel.hasRole(offered, role[4]) and mine or others
        list[#list + 1] = {
            role = role,
            name = L.dungeonGuideRoleNames[role[1]],
            text = boss.roles[role[1]] or L.dungeonGuidePlans[boss.plan][index + 1],
        }
    end
    return mine, others
end

function View:roleSteps(entries, tone)
    for _, entry in ipairs(entries) do
        local role = entry.role
        self.blocks:step(entry.text, nil, role[2], Theme.roleColors[role[3]], entry.name, tone)
    end
end

--- The role of the player, in evidence.
function View:layoutRole(mine, others)
    if #mine > 0 then
        self.blocks:title(L.dungeonGuideRoleTitle)
        self:roleSteps(mine, #others > 0 and "own" or nil)
    end
end

--- The other roles: one line that opens, or all of them when the role is not
--- known.
function View:layoutOthers(mine, others)
    local blocks = self.blocks
    if #others == 0 then
        return
    elseif #mine == 0 then
        blocks:title(L.dungeonGuideRoles)
        self:roleSteps(others)
        return
    end
    local names = {}
    for index, entry in ipairs(others) do
        names[index] = entry.name
    end
    blocks:fold(L.dungeonGuideOtherRoles, table.concat(names, " · "), self.others, function()
        self.others = not self.others
        self:layoutPage()
    end)
    if self.others then
        self:roleSteps(others, "other")
    end
end

-- More abilities than these go under the page, over its whole width.
local besideDrawing = 4

function View:layoutBoss(entry)
    local boss = entry.guide
    if not boss then
        self.blocks:text(L.dungeonGuideMissingText)
        return
    end
    local blocks, mine, others = self.blocks, self:readRoles(boss)
    local columns = self.wide and (self.bodyWidth >= 960 and 3 or 2) or 1
    local function cards(list, wide)
        blocks:grid(list, wide and columns or 1, 12, function(ability)
            blocks:card(ability)
        end)
    end
    local function steps()
        if boss.steps then
            blocks:title(L.dungeonGuideSteps)
            for index, step in ipairs(boss.steps) do
                blocks:step(step, index)
            end
        end
    end
    local function mistakes()
        if boss.mistakes then
            blocks:title(L.dungeonGuideMistakes)
            for _, mistake in ipairs(boss.mistakes) do
                blocks:step(mistake, nil, "watch", colors.danger)
            end
        end
    end
    local function abilities(wide)
        if #boss.common > 0 then
            blocks:title(boss.phases and L.dungeonGuideAlways or L.dungeonGuideAbilities)
            cards(boss.common, wide)
        end
    end
    if boss.phases then
        self:layoutRole(mine, others)
        self:pair(boss.steps and steps, boss.mistakes and mistakes)
        -- Each phase has its drawing and its abilities together.
        for _, phase in ipairs(boss.phases) do
            blocks:title(phase.title)
            self:beside(function()
                blocks:text(phase.text)
                cards(phase.abilities)
            end, function()
                self:drawing(phase.draw, entry.group)
            end)
        end
        abilities(true)
        self:layoutOthers(mine, others)
    else
        local near = self.wide and #boss.common <= besideDrawing
        self:beside(function()
            self:layoutRole(mine, others)
            steps()
            mistakes()
            self:layoutOthers(mine, others)
        end, function()
            blocks:title(L.dungeonGuidePositions)
            self:drawing(boss.draw or Diagram.scenes[boss.plan], entry.group)
            if near then
                abilities()
            end
        end)
        if not near then
            abilities(true)
        end
    end
    blocks:text(L.dungeonGuideSource, true)
end

function View:layoutPage()
    if not self.width or not self.key then
        return
    end
    local stop = self.chosen
    self.bodyWidth, self.wide = self.width - 26, self.width >= wideWidth
    self.head:setStop(self.core.platform, stop, self.count)
    local walk = stop.kind == "overview" and addon.DungeonWalkHud.offered(self.core.platform, self.key)
    self.walk:SetShown(walk)
    self.body:SetPoint("TOPLEFT", 0, -self.head:arrange(self.width, walk and self.walk or nil))
    self.blocks:begin(self.bodyWidth, 0)
    if stop.kind == "overview" then
        self:layoutOverview()
    elseif stop.kind == "mobs" then
        local columns = self.wide and (self.bodyWidth >= 960 and 3 or 2) or 1
        self.blocks:grid(self.guide.mobs, columns, 12, function(mob)
            self.blocks:card(mob)
        end)
        self.blocks:text(L.dungeonGuideSource, true)
    else
        self:layoutBoss(stop)
    end
    self.blocks:finish()
end

function View:refresh()
    if not self.key then
        self:open(Catalogue.chosen or Model.start(self.core, addon.DungeonUpgrades.of(self.core):member()))
    end
    if self:readWays() and self.chosen.kind == "overview" then
        self:layoutPage()
    end
    self:arrange()
    Portrait.settle(self.core.platform)
end
