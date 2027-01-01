local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Catalogue, Route, Mouse = addon.DungeonCatalogue, addon.DungeonRoute, addon.ActivitiesView
local Parts, Sheet = addon.PadParts, addon.PadSheet

-- A dungeon with the joystick: its bosses, its quests and the pieces for the
-- character, a chapter at a time under its picture. What it holds is read by
-- ActivitiesView; here it is only placed.
local View = setmetatable({}, { __index = Mouse })
View.__index = View
addon.PadDungeon = View

-- The buttons beside the golden one, each there only when it leads somewhere.
local function buildWays(self)
    local pane, go = self.pane, self.go
    local function way(caption, run)
        local control = Theme.actionButton(pane, "secondary", caption, 100, run, Parts.button)
        Theme.buttonFont(control, "padBody")
        control:SetWidth(math.ceil(Theme.textWidth(control.label, 9)) + 36)
        return control
    end
    self.map = way(L.entrance.go, function()
        go.enter(self.key)
    end)
    -- Stratholme has a second way in.
    self.second = way(L.padDungeon.second, function()
        go.enter(self.key, 2)
    end)
    for door, control in ipairs({ self.map, self.second }) do
        Theme.hint(control, function()
            return L.entrance.goTip, addon.DungeonEntrance.lines(self.key, door)
        end)
    end
    -- Only for who can create one.
    self.event = way(L.calendarSave, function()
        go.plan(self.key)
    end)
    self.ways = { self.map, self.second, self.event }
end

local function placeWays(self)
    local x = 0
    for _, control in ipairs(self.ways) do
        if control:IsShown() then
            control:ClearAllPoints()
            control:SetPoint("BOTTOMLEFT", x, 10)
            x = x + control:GetWidth() + 12
        end
    end
end

-- The sources that are not a boss, each with its own title in the loot.
local function others(key)
    local list = {}
    for _, group in ipairs((Catalogue.lootGroups(key) or { groups = {} }).groups) do
        if not group.index then
            list[#list + 1] = group
        end
    end
    return list
end

-- What the character would wear, the best first, with who has it; then what the
-- chests hold. Returns also how many pieces are to wear.
function View:lootSections()
    local platform, from = self.core.platform, {}
    for _, group in ipairs(Catalogue.lootGroups(self.key).groups) do
        for _, id in ipairs(group.items) do
            from[id] = from[id] or group
        end
    end
    local rows, sections = {}, {}
    for _, item in ipairs(self.upgrades:best(self.key, self.selected)) do
        local facts = Catalogue.itemFacts(platform, item.id)
        rows[#rows + 1] = {
            id = item.id,
            value = item,
            facts = facts,
            slot = addon.DungeonLootModel.slot(facts),
            group = from[item.id],
        }
    end
    sections[1] = rows[1] and { title = L.dungeonLootGroups.mine, rows = rows } or nil
    for _, group in ipairs(others(self.key)) do
        local own = {}
        for _, section in ipairs(self.loot:sections({ group })) do
            for _, item in ipairs(section.rows) do
                own[#own + 1] = item
            end
        end
        if own[1] then
            sections[#sections + 1] = { title = Widgets.display(Catalogue.sourceName(group)), rows = own }
        end
    end
    return sections, #rows
end

function View:placeChapters()
    local names = L.dungeonChapters
    self.sheet.chapters:set({
        { "bosses", names.bosses },
        { "quests", names.quests },
        { "loot", names.loot },
    }, self.chapter)
end

function View:drawBosses(width)
    local best = {}
    for _, item in ipairs(self.upgrades:best(self.key, self.selected)) do
        best[item.id] = true
    end
    return self.route:arrange(width, function(items)
        local count = 0
        for _, id in ipairs(items) do
            count = count + (best[id] and 1 or 0)
        end
        return count
    end)
end

-- Nothing to wear here, or nothing yet: the pieces are compared a few at a time.
local function nothing(row)
    local loot = row.loot
    if row.lootReading or not loot or loot.pending then
        return L.activityLootLoading
    end
    return loot.noEquipment and L.activityLootNoEquipment or L.padDungeon.none
end

function View:place()
    local sheet, row = self.sheet, self.selected
    if not sheet.width or not row then
        return
    end
    -- An expedition that the catalogue does not know has only its quests.
    local known = self.key ~= nil
    self.chapter = known and (self.chapter or "bosses") or self.chapter
    local top = sheet:head({
        title = Widgets.display(row.name),
        text = self:summary(row),
        subject = known and addon.Art.dungeonSubject(self.key) or row,
    })
    if known then
        self:placeChapters()
    else
        sheet.chapters:set({}, nil)
    end
    sheet:place(top, self.map:IsShown() or self.event:IsShown())
    local width = math.floor(sheet.width / Sheet.zoom)
    local height
    local quests = self.chapter == "quests" and known
    self.questHost:SetShown(quests)
    sheet.scroll:SetShown(not quests)
    self.route.frame:SetShown(known and self.chapter == "bosses")
    self.lower:SetShown(not known)
    self.loot:hide()
    self.none:Hide()
    if quests then
        self.questHost:SetPoint("TOPLEFT", 0, -top / Sheet.zoom)
        self.quests:arrange(width)
        self.quests:refresh()
        sheet.fade:Hide()
        return
    elseif not known then
        self.details:arrange(width)
        height = self.lower:GetHeight() or 1
    elseif self.chapter == "bosses" then
        height = self:drawBosses(width)
    else
        local sections, wear = self:lootSections()
        if wear == 0 then
            self.none:SetWidth(width)
            Theme.setText(self.none, nothing(row))
            self.none:Show()
        end
        height = self.loot:list(sections, width, wear == 0 and 34 or 0)
    end
    sheet:sized(width, height + 6)
end

function View:show(row)
    self.sheet.art:SetShown(row ~= nil)
    if not row then
        return
    end
    local platform, key = self.core.platform, self.key
    local data = key and addon.DungeonEntrance.data(key)
    local entrance = data ~= nil
        and addon.DungeonLootModel.current(platform) ~= key
        and addon.Navigation.canOpenMap(platform) == true
    self.map:SetShown(entrance)
    self.second:SetShown(entrance and addon.DungeonEntrance.other(key) ~= nil)
    self.event:SetShown(key ~= nil and addon.CalendarPlan.allowed(self.core, key))
    placeWays(self)
    if self.inside then
        self.sheet:answer(L.dungeonWalk.open, function()
            self.go.walk(key)
        end)
    else
        local activity = self.core.groups:ready() and row.activity
        self.sheet:answer(activity and L.activityOpenGroup or nil, function()
            self.go.group(activity)
        end)
    end
    if key and self.routeKey ~= key then
        self.routeKey = key
        addon.BossPortrait.stock(self.core, key)
        self.route:set(key, true)
    end
    if not key then
        self.details:set(row)
    elseif self.quests.key ~= key then
        self.quests:open(key)
    else
        self.quests:read()
        self.quests:draw()
    end
    self:place()
end

function View:refresh()
    local resized = self.sheet:measure()
    Mouse.refresh(self)
    if resized or self.chapter == "loot" and self.loot.pending then
        self:place()
    end
end

--- Back from a boss: on the last one seen, also when LT and RT went to another.
function View:returned()
    local seen, ui = addon.PadGuide.seen, addon.GamepadPage.ui
    if ui and ui.frame and self.chapter == "bosses" and seen and seen.key == self.key then
        ui.frame.begin = self.route:token(seen.stop)
    end
end

function View:chooseChapter(chapter)
    self.chapter = chapter
    self.sheet:top()
    self:place()
end

--- B goes back to the list of the dungeons; the chapters are in the bar.
function View:shellPath()
    return {
        { text = L.navigationTabs.dungeonLoot, open = self.go.list },
        { text = self.key and Widgets.display(Catalogue.name(self.core.platform, self.key)) or "" },
    }
end

-- «In Panoramica» or not, in «Altro».
function View:more()
    local guides, id = addon.Guides.of(self.core), self.key and addon.Guides.id("dungeon", self.key)
    if not id then
        return {}
    end
    if not guides:follows(id) and guides:full() then
        -- One has to go first: there they can be taken away.
        return { { L.padDungeon.full:format(addon.Guides.limit), self.home } }
    end
    return {
        {
            L.guideFollow,
            self.follow,
            checked = function()
                return guides:follows(id) ~= nil
            end,
        },
    }
end

function View.new(core, frame, title, go)
    local self = setmetatable({ core = core, go = go, signed = true }, View)
    self.upgrades = addon.DungeonUpgrades.of(core)
    local sheet = Sheet.new(core, frame, title, function(chapter)
        self:chooseChapter(chapter)
    end, function()
        return false
    end)
    self.sheet, self.pane, self.scroll, self.group = sheet, sheet.pane, sheet.scroll, sheet.gold
    buildWays(self)
    self.route = Route.new(sheet.content, core.platform, function(stop)
        go.guide(self.key, stop.group or stop.kind)
    end)
    self.route.frame:SetPoint("TOPLEFT", 0, -4)
    self.loot = addon.PadLoot.new(core, sheet.content, go.upgrade)
    self.none = Theme.text(sheet.content, "body", colors.secondary)
    self.none:SetWordWrap(true)
    self.none:SetPoint("TOPLEFT", 0, -10)
    self.lower = CreateFrame("Frame", nil, sheet.content)
    self.lower:SetPoint("TOPLEFT")
    self.details = addon.ActivityDetails.new(self.lower, core.platform, function()
        return core.upgrades
    end)
    local host = CreateFrame("Frame", nil, sheet.pane)
    host:SetScale(Sheet.zoom)
    host:SetPoint("BOTTOMRIGHT", 0, 62 / Sheet.zoom)
    self.questHost = host
    self.quests = addon.DungeonQuestsView.new(core, host, nil, go)
    self.follow = Parts.hidden(sheet.pane, function()
        local guides, id = addon.Guides.of(core), addon.Guides.id("dungeon", self.key)
        guides:follow(id, guides:follows(id) == nil)
    end)
    self.home = Parts.hidden(sheet.pane, go.home)
    return self
end
