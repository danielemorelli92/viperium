local _, addon = ...
local L, Theme = addon.L, addon.Theme
local Bis, Road, Gear, Detail = addon.BisView, addon.WishRoadView, addon.BisGearView, addon.BisDetail
local Parts, Wish = addon.PadParts, addon.WishParts

-- Percorso BIS with the joystick: where to go, what goes on meanwhile and the
-- places of the character are three lists turned by LT and RT, the goal is
-- turned by LB and RB. What each row says comes from the pages of the mouse
-- (WishRoadView, BisGearView); the detail of a card is theirs, larger.
local View = setmetatable({}, { __index = Bis })
View.__index = View
addon.PadBis = View

local lists = { "todo", "meanwhile", "gear" }

local function piecesOf(core, pieces)
    local rows = {}
    for index, fact in ipairs(pieces) do
        local id = Wish.final(fact)
        local first = fact.target and L.bis.take:format(Wish.colored(core, fact.id))
        rows[index] = { id, Wish.name(core, id), first or Wish.source(core, fact), Wish.quality(id) }
    end
    return rows
end

local function part(title, rows)
    return rows[1] and { title, rows } or nil
end

-- Where to go ---------------------------------------------------------------------

function View:stepSheet(step)
    local meta = { step.climb and L.itemStepLevelNow:format(step.from) or Wish.gives(step, true) }
    if step.raid then
        meta[2] = L.wish.raid
    elseif step.effort then
        meta[2] = L.equipmentEffortShort[step.effort]
    end
    local parts = {}
    parts[1] = part(L.padBis.take, piecesOf(self.core, step.pieces))
    parts[#parts + 1] = part(L.padBis.why, self.help:reasons(step))
    return {
        title = Wish.place(self.core, step),
        text = table.concat(meta, " · "),
        subject = Wish.subject(step),
        parts = parts,
    }
end

function View:stepEntry(step)
    local caption, run = self.help:way(step)
    local first = step.pieces[1]
    return {
        key = Detail.key(step),
        name = Wish.place(self.core, step),
        text = (Road.about(self.core, step)),
        item = not step.climb and first and Wish.final(first) or nil,
        icon = (step.climb or not first) and "quest" or nil,
        open = function()
            self.help:openStep(step)
        end,
        primary = { caption, run },
        dungeon = self.help:joins(step) and step.dungeon or nil,
        sheet = function()
            return self:stepSheet(step)
        end,
    }
end

-- Meanwhile -----------------------------------------------------------------------

function View:errandEntry(row, index)
    local data = self.help:errand(row)
    local pieces = row.pieces or data.pieces or {}
    local first = data.pieces and data.pieces[1]
    local lines = {}
    for line in (data.text or ""):gsub(":\n", ": "):gmatch("[^\n]+") do
        lines[#lines + 1] = line
    end
    return {
        key = row.group and Detail.key(row) .. ":" .. index or "piece:" .. row.id,
        name = data.name,
        color = data.item and Wish.quality(data.item) or nil,
        text = lines[1],
        value = data.right ~= "" and data.right or nil,
        item = not data.sign and first and first.id or nil,
        icon = data.sign,
        open = data.open,
        sheet = function()
            local parts, subject = {}, nil
            parts[1] = part(L.bis.detail.forPieces, piecesOf(self.core, pieces))
            if first then
                subject = addon.ItemSteps.subject(self.core, first.id, first.way)
            end
            return {
                title = data.name,
                color = data.item and Wish.quality(data.item) or nil,
                text = table.concat(lines, " · "),
                subject = subject,
                parts = parts,
            }
        end,
    }
end

-- What is missing -------------------------------------------------------------------

function View:gearSheet(stop, entry)
    local core, gear, facts = self.core, self.gear, {}
    local list, kind = gear:choices(stop)
    facts[1] = {
        self.reading.other and L.bis.mine or L.goalsNow,
        stop.worn and Wish.colored(core, stop.worn) or L.goalsEmpty,
    }
    local aim = list[#list].id
    for _, step in ipairs(list) do
        local label = step.kind == "both" and L.bis.both or L.bis.modes[step.kind]
        facts[#facts + 1] = { label, Wish.colored(core, step.id) }
        aim = step.kind == kind and step.id or aim
    end
    local steps = Gear.stepsOf(core, aim, kind)
    local rows = {}
    for index, step in ipairs(steps) do
        rows[index] = { index == 1 and "right" or "dot", step.title, step.meta }
    end
    entry.primary = steps[1] and gear:button(steps[1], aim) or nil
    return {
        title = L.equipmentSlots[stop.slot],
        text = entry.state,
        facts = facts,
        parts = { part(L.bis.how:format(Wish.name(core, aim)), rows) },
        subject = addon.ItemSteps.subject(core, aim, self:road():facts(aim, kind ~= "pre").way),
    }
end

function View:gearEntry(stop)
    local id, done, text = self.gear:shows(stop)
    local entry = {
        key = "slot:" .. stop.slot,
        name = Wish.name(self.core, id),
        color = Wish.quality(id),
        text = L.equipmentSlots[stop.slot] .. " · " .. text,
        item = id,
        state = text,
        extra = done,
        open = function()
            self.ways.piece(id)
        end,
    }
    function entry.sheet()
        return self:gearSheet(stop, entry)
    end
    return entry
end

-- The page ---------------------------------------------------------------------------

-- The rows of the three lists: of the places, the ones that want something first.
function View:sort(road)
    local rows = { todo = {}, meanwhile = {}, gear = {} }
    for index, step in ipairs(road.steps) do
        rows.todo[index] = self:stepEntry(step)
    end
    for index, row in ipairs(road.meanwhile) do
        rows.meanwhile[index] = self:errandEntry(row, index)
    end
    local there = {}
    for _, stop in ipairs(road.stops or {}) do
        local entry = self:gearEntry(stop)
        local into = entry.extra and there or rows.gear
        into[#into + 1] = entry
    end
    local missing = #rows.gear
    for _, entry in ipairs(there) do
        rows.gear[#rows.gear + 1] = entry
    end
    return rows, { todo = #rows.todo, meanwhile = #rows.meanwhile, gear = missing }
end

function View:drawGoals(road)
    local chapters = {}
    for index, mode in ipairs(addon.BisRoad.modes()) do
        local goal, name = road.goals[mode], L.bis.modes[mode]
        if goal and goal.total > 0 then
            name = L.padBis.goal:format(name, goal.done, goal.total)
        end
        chapters[index] = { mode, name }
    end
    self.goals:set(chapters, road.mode)
    local name = road.build and addon.PreRaid.buildName(road.build)
    local who = name and road.level and L.bis.who:format(name, road.level) or name or ""
    Theme.setText(self.who, name and road.other and L.bis.otherBuild:format(name) or who)
end

function View:refresh()
    if not self.core:verified() then
        return
    end
    local bis, width = self:road(), math.floor(self.pane:GetWidth() or 0)
    local road, new = bis:read()
    if not new and self.drawn == road and self.width == width then
        return
    end
    self.drawn, self.width, self.reading = road, width, road
    local help, gear = self.help, self.gear
    help.road, gear.road, gear.bis = road, road, bis
    help:know(road)
    if help.detail and help.detail.key then
        help:showDetail(help.detail.key)
    end
    self:drawGoals(road)
    local rows, counts = self:sort(road)
    if self.tab == "meanwhile" and not rows.meanwhile[1] then
        self.tab = "todo"
    end
    local names = {}
    for _, key in ipairs(lists) do
        if key == "todo" or rows[key][1] then
            names[#names + 1] = { key, L.padBis.lists[key], counts[key] }
        end
    end
    local entries, message = rows[self.tab], nil
    if self.tab == "todo" then
        -- Nowhere to go: why, and the way out as the only row.
        local note, caption, run = help:say(road)
        if note and caption then
            entries = { { key = "lead", extra = true, name = caption, icon = "right", open = run } }
            entries[1].sheet = function()
                return { title = caption, note = note }
            end
        else
            message = note
        end
    elseif not entries[1] then
        message = L.goalsOwnState[road.state or "reading"]
    end
    self.list:set(names, self.tab, entries, message)
end

--- Shows one of the lists; the tabs of the mouse have the same names.
function View:open(tab)
    self.help:closeDetail()
    self.tab, self.drawn = L.padBis.lists[tab] and tab or "todo", nil
    self:refresh()
end

function View:openFirst()
    self:open("todo")
    local road = self.reading
    local first = road and (road.steps[1] or road.meanwhile[1])
    if first then
        self.help:showDetail(Detail.key(first))
    end
end

function View:choose(tab)
    if tab == "detail" then
        return self:openFirst()
    end
    self:open(tab or self.tab)
end

--- What «Altro» offers: a group for the chosen place, and another build.
function View:more()
    if not self.signed then
        return {}
    end
    local shown = self.list.shown
    local more = {}
    if shown and shown.dungeon then
        more[1] = { L.wish.group, self.group, own = true }
    end
    more[#more + 1] = { L.bis.chooseBuild, self.builds }
    return more
end

function View:arrangeBuilds()
    self.builds:SetWidth(300)
end

function View.new(core, frame, heading, go)
    local self = setmetatable({ core = core, tab = "todo", ways = go }, View)
    local pane = Parts.pane(frame, heading)
    self.pane = pane
    self.bis, self.squads = addon.BisRoad.of(core), addon.Squads.of(core)
    self.list = addon.PadList.new(core, pane, function(key)
        self:open(key)
    end)
    local function aim(mode)
        self.bis:choose(mode)
        self:road():dirty()
        self:open(self.tab)
    end
    self.goals = Parts.chapters(pane, core.platform, aim)
    self.who = Parts.line(self.list.pane, "padNote", Theme.colors.secondary)
    self.who:SetPoint("BOTTOMLEFT", 0, 6)
    self.group = Parts.hidden(pane, function()
        local shown = self.list.shown
        if shown and shown.dungeon then
            go.group(shown.dungeon)
        end
    end)
    self:addBuilds()
    -- Only «Altro» opens it: its choices come down from the top of the list.
    self.builds:ClearAllPoints()
    self.builds:SetPoint("BOTTOMLEFT", pane, "TOPLEFT")
    self.builds.host = pane
    self.builds:Hide()
    local larger = CreateFrame("Frame", nil, pane)
    larger:SetPoint("TOPLEFT")
    larger:SetPoint("BOTTOMRIGHT", 0, 9)
    larger:SetScale(addon.GamepadStage.zoom)
    -- Of the pages of the mouse only what they know, without their frames: the
    -- detail of a card takes the place of the list.
    local help = setmetatable({ core = core, pane = larger, top = 0, scroll = self.list.pane }, Road)
    help.go = setmetatable({
        detail = function(key)
            help:showDetail(key)
        end,
        list = function() end,
        mode = aim,
    }, { __index = go })
    help.facts = function(id)
        return self:road():facts(id)
    end
    function help.showDetail(own, key)
        Road.showDetail(own, key)
        self.signed = self.list.pane:IsShown()
    end
    function help.closeDetail(own)
        Road.closeDetail(own)
        self.signed = true
    end
    self.help, self.signed = help, true
    self.gear = setmetatable({ core = core, go = go }, Gear)
    self:watch()
    return self
end
