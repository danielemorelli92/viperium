local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Catalogue, Plan = addon.DungeonCatalogue, addon.DungeonPlan
local Head, Picker, Parts = addon.DungeonHead, addon.DungeonPickerView, addon.PageParts
-- Dungeon › a dungeon: its picture with where it is, then three chapters: the
-- bosses in order, each with its guide, the quests and the pieces for the
-- character. An expedition the client lists but the catalogue does not know has
-- no chapters and shows only its quests.
local View = {}
View.__index = View
addon.ActivitiesView = View

local heroHeight, gap = 108, 10
local artWidth = 320
-- Over the first row of bosses: the title, the legend and the two buttons.
local routeTop = 40

--- go: the navigation between the pages of a dungeon (UI.dungeonPages).
function View.new(core, frame, heading, go)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local self =
        setmetatable({ core = core, pane = pane, go = go, upgrades = addon.DungeonUpgrades.of(core) }, View)
    local card = CreateFrame("Frame", nil, pane)
    card:SetAllPoints()
    self.card = card
    local hero = CreateFrame("Frame", nil, card)
    hero:SetPoint("TOPLEFT")
    hero:SetPoint("TOPRIGHT")
    hero:SetHeight(heroHeight)
    self.hero = hero
    self.heroArt = addon.ActivityDetails.artwork(hero, core.platform, artWidth, heroHeight)
    self.heroArt:ClearAllPoints()
    Theme.inside(self.heroArt, hero)
    local text = CreateFrame("Frame", nil, hero)
    text:SetAllPoints()
    text:SetFrameLevel(hero:GetFrameLevel() + 3)
    Theme.roundLine(text, colors.divider)
    self.title = Theme.text(text, "banner", colors.goldBright)
    self.title:SetPoint("BOTTOMLEFT", 20, 34)
    self.title:SetWordWrap(false)
    if self.title.SetShadowOffset then
        self.title:SetShadowColor(0, 0, 0, 1)
        self.title:SetShadowOffset(0, -2)
    end
    self.subtitle = Theme.text(text, "body", colors.railText)
    self.subtitle:SetPoint("BOTTOMLEFT", 20, 14)
    self.subtitle:SetWordWrap(false)
    self.group = Theme.actionButton(text, "primary", L.activityOpenGroup, 150, function()
        if self.selected and self.selected.activity then
            go.group(self.selected.activity)
        end
    end)
    self.map = Theme.actionButton(text, "secondary", L.entrance.go, 90, function()
        go.enter(self.key)
    end)
    Theme.hint(self.map, function()
        return L.entrance.goTip, addon.DungeonEntrance.lines(self.key, 1)
    end)
    -- Stratholme has a second way in: the same button asks which.
    self.doors = addon.NamePicker.dropdown(text, L.entrance.go, 130, 0, 0, function(_, menu)
        local other = addon.DungeonEntrance.other(self.key)
        for door, name in ipairs({ L.entrance.main, other or L.entrance.main }) do
            local need = addon.DungeonEntrance.need(self.key, door)
            name = need and L.entrance.doorNeeds:format(name, need.title) or name
            menu:CreateButton(name, function()
                go.enter(self.key, door > 1 and door or nil)
            end)
        end
    end)
    Theme.hint(self.doors, function()
        return L.entrance.goTip, addon.DungeonEntrance.lines(self.key, 1)
    end)
    self.walk = Theme.actionButton(text, "primary", L.dungeonWalk.open, 100, function()
        go.walk(self.key)
    end)
    Theme.hint(self.walk, L.dungeonWalk.openTip)
    -- Only for who can create one.
    self.event = Theme.actionButton(text, "secondary", L.calendarSave, 100, function()
        go.plan(self.key)
    end)
    for _, control in ipairs({ self.group, self.walk, self.map, self.event }) do
        control:SetWidth(math.max(90, math.ceil(Theme.textWidth(control.label, 7)) + 30))
    end
    self.strip = Parts.chapters(card, function(chapter)
        self:chooseChapter(chapter)
    end)
    self.strip:SetPoint("TOPLEFT", 0, -heroHeight - gap)
    self.strip:SetPoint("TOPRIGHT", 0, -heroHeight - gap)
    self.follow = addon.FollowButton.new(self.strip, core, 30, true)
    self.strip.side = self.follow
    self.body = CreateFrame("Frame", nil, card)
    self.body:SetPoint("BOTTOMRIGHT")
    self.scroll = Widgets.scrollFrame(self.body)
    local content = self.scroll.content
    self:buildBosses(content)
    self.lower = CreateFrame("Frame", nil, content)
    self.details = addon.ActivityDetails.new(self.lower, core.platform, function()
        return core.upgrades
    end)
    self.details.openSource = function(source, item)
        go.loot(self.key, source, item)
    end
    self.questHost = CreateFrame("Frame", nil, self.body)
    self.questHost:SetAllPoints()
    self.quests = addon.DungeonQuestsView.new(core, self.questHost, nil, go)
    -- The invented scenes bring the plan with them.
    self.quests.given = function()
        return self.rehearsal and self.selected and self.selected.plan
    end
    self.empty = Theme.text(pane, "body", colors.muted)
    self.empty:SetWordWrap(true)
    self.empty:SetPoint("TOPLEFT", 4, -8)
    self.empty:SetPoint("TOPRIGHT", -4, -8)
    self.loadingView = addon.LoadingView.new(pane)
    self.loadingView.pane:SetHeight(108)
    self.loadingView.pane:SetPoint("TOPLEFT", 0, 0)
    self.loadingView.pane:SetPoint("TOPRIGHT", 0, 0)
    pane:HookScript("OnSizeChanged", function(_, width)
        self:arrange(width)
    end)
    return self
end

-- The chapter of the bosses: the title with what the green number says, the map
-- with the way and the enemies, then every boss.
function View:buildBosses(content)
    local go = self.go
    local bosses = CreateFrame("Frame", nil, content)
    bosses:SetPoint("TOPLEFT")
    self.bosses = bosses
    self.routeTitle = Theme.text(bosses, "bar", colors.goldTitle)
    self.routeTitle:SetPoint("TOPLEFT", 0, -6)
    self.routeTitle:SetText(L.dungeonBossesTitle)
    self.legend = addon.DungeonRoute.count(bosses)
    self.legend:SetPoint("LEFT", self.routeTitle, "RIGHT", 24, 0)
    self.legend.text:SetText("1")
    self.legend.name = Theme.text(self.legend, "meta", colors.secondary)
    self.legend.name:SetPoint("LEFT", self.legend, "RIGHT", 7, 0)
    self.legend.name:SetText(L.dungeonBossesLegend)
    self.mobs = Theme.actionButton(bosses, "secondary", L.dungeonGuideMobs, 80, function()
        go.guide(self.key, "mobs")
    end, 28)
    self.way = Theme.actionButton(bosses, "secondary", L.dungeonGuideOverview, 80, function()
        go.guide(self.key, "overview")
    end, 28)
    for _, control in ipairs({ self.mobs, self.way }) do
        control:SetWidth(math.ceil(Theme.textWidth(control.label, 7)) + 26)
    end
    self.route = addon.DungeonRoute.new(bosses, self.core.platform, function(stop)
        go.guide(self.key, stop.group)
    end)
    self.route.frame:SetPoint("TOPLEFT", 0, -routeTop)
end

--- The path shown in the bar: the list of dungeons and this one.
function View:shellPath()
    if not self.key then
        return { { text = L.navigationTabs.dungeonLoot, open = self.go.list } }
    end
    return Head.path(self.core.platform, self.go, self.key)
end

--- The line under the name: level and place.
function View:summary(row)
    local parts, entry = {}, self.entry
    local activity = row.activity
    if entry then
        if entry.raid then
            parts[1] = L.dungeonLootRaid
        end
        parts[#parts + 1] = Picker.levels(entry)
        local zone = entry.zone and addon.NameCatalog.zoneName(self.core.platform, entry.zone)
        parts[#parts + 1] = zone and Widgets.display(zone) or nil
    elseif activity and activity.low > 0 and activity.high < 100 then
        parts[1] = L.signalLevelRange:format(activity.low, activity.high)
    elseif activity then
        parts[1] = addon.DungeonDraftView.range(activity.low, activity.high)
    end
    local left = entry and entry.low - (self.upgrades:level() or entry.low) or 0
    if left > 0 then
        parts[#parts + 1] = left == 1 and L.activityGoalOneLevel or L.activityGoalLevels:format(left)
    end
    return table.concat(parts, " · ")
end

--- Opens a dungeon of the catalogue, on its bosses or on another chapter.
function View:open(key, chapter)
    self.chapter = chapter or "bosses"
    self.exactRecommendation, self.target = nil, nil
    self.key, Catalogue.chosen = key, key
    self.scroll:SetVerticalScroll(0)
    -- Drawn again also when only the chapter is another one.
    self.selected = nil
    self:refresh()
    self:changed()
end

function View:changed()
    if self.onTab then
        self.onTab()
    end
end

function View:selectExactRecommendation(target)
    if target.id == nil or target.kind ~= "dungeon" or not target.dungeonKey then
        return false
    end
    self.key, self.target, self.selected = target.dungeonKey, nil, nil
    Catalogue.chosen = target.dungeonKey
    self.exactRecommendation = target
    return true
end

--- Opens an expedition the addon advises, also one without a catalogue key.
function View:showRecommendation(target)
    if target.dungeonKey then
        return self:open(target.dungeonKey, target.chapter)
    end
    self.exactRecommendation, self.key, self.target = nil, nil, target
    self:refresh()
    self:changed()
end

function View:chooseChapter(chapter)
    if self.chapter ~= chapter then
        self.chapter = chapter
        self.scroll:SetVerticalScroll(0)
        self:place()
    end
end

function View:itemInfoUpdated(id, available)
    self.quests:itemInfoUpdated(id, available)
    if available and self.selected and self.details.requested[id] then
        self.details.requested[id] = false
        self:placeLower()
    end
end

-- A dungeon nothing recommends now: its quests from the catalogue. Kept until
-- the level or the snapshot change.
function View:plannedRow(snapshot)
    local platform, member = self.core.platform, self.upgrades:member()
    local level = self.upgrades:level()
    local planned = self.planned
    if not planned or planned.key ~= self.key or planned.level ~= level or planned.snapshot ~= snapshot then
        local faction = platform:read(platform.api.UnitFactionGroup, "player")
        planned = {
            key = self.key,
            level = level,
            snapshot = snapshot,
            row = {
                kind = "dungeon",
                id = 0,
                dungeonKey = self.key,
                name = Catalogue.name(platform, self.key),
                activity = self:activity(member),
                quests = {},
                preparation = {},
                plan = level
                    and Plan.build(platform, self.key, Plan.character(platform, member, level, faction)),
            },
        }
        self.planned = planned
    end
    return planned.row
end

-- The group finder entry of the open dungeon, for the group form.
function View:activity(member)
    local platform = self.core.platform
    if not self.byDungeon then
        local rows = addon.SignalReader.dungeons(platform, member and member.level, true)
        if not rows then
            return nil
        end
        self.byDungeon = select(2, Catalogue.forActivities(platform, rows))
    end
    return self.byDungeon[self.key]
end

-- The loot of a dungeon outside the advice: the upgrades known so far.
function View:readLoot(row)
    if not self.planned or row ~= self.planned.row then
        return false
    end
    local items = Catalogue.equipment(self.key) or {}
    local measured = self.upgrades:measure(items)
    if measured or not row.loot or row.loot.pending and self.upgrades:done(items) then
        local builds = self.upgrades.builds
        row.loot = {
            useful = self.upgrades:best(self.key),
            build = builds and addon.DungeonLoot.caption(builds),
            dual = builds and builds.second ~= nil,
            pending = not self.upgrades:done(items),
        }
        return true
    end
    return false
end

function View:findRow(rows)
    local exact = self.exactRecommendation
    for _, row in ipairs(rows) do
        if exact then
            if row.kind == exact.kind and row.id == exact.id and row.dungeonKey == exact.dungeonKey then
                return row
            end
        elseif self.key and row.dungeonKey == self.key then
            return row
        elseif not self.key and self.target and row.id == self.target.id then
            return row
        end
    end
end

-- Without a choice: the dungeon last seen, the advised one or the one to aim at.
function View:choose(rows)
    local first = rows[1]
    self.key = not self.rehearsal and Catalogue.chosen or first and first.dungeonKey or nil
    if not self.key and first then
        self.target = first
    elseif not self.key then
        self.key = Catalogue.forLevel(self.upgrades:level() or 1)
    end
end

function View:refresh()
    local snapshot, loading = self.core.activities:snapshot()
    local rows = snapshot and snapshot.dungeons or {}
    if not self.key and not self.target and (snapshot or not loading) then
        self:choose(rows)
        self:changed()
    end
    self.entry = nil
    for _, entry in ipairs(Catalogue.journal()) do
        if entry.key == self.key then
            self.entry = entry
        end
    end
    local row = self:findRow(rows)
    if not row and self.key and not self.exactRecommendation then
        row = self:plannedRow(snapshot)
    end
    local measured = row and self.key and self:readLoot(row)
    local service = self.core.upgrades
    local revision, bag = service and service.personalRevision, service and service:wornBagRevision()
    local inside = addon.DungeonWalkHud.offered(self.core.platform, self.key)
    local changed = self.personalService ~= service
        or self.personalRevision ~= revision
        or self.personalBagRevision ~= bag
        or self.personalOwner ~= self.core.character
        or self.snapshot ~= snapshot
        or self.selected ~= row
        or self.loading ~= loading
        or self.inside ~= inside
        or measured
    self.personalService, self.personalRevision, self.personalBagRevision, self.personalOwner =
        service, revision, bag, self.core.character
    self.snapshot, self.selected, self.loading, self.inside = snapshot, row, loading, inside
    self.group:SetEnabled(self.core.groups:ready())
    addon.BossPortrait.settle(self.core.platform)
    if changed then
        self:show(row, snapshot, loading)
    elseif row and self.key then
        local plan = self.quests.plan
        self.quests:refresh()
        if self.quests.plan ~= plan then
            self:placeChapters()
        end
    end
end

function View:show(row, snapshot, loading)
    self.card:SetShown(row ~= nil)
    local read = snapshot and snapshot.hasDungeons
    local waiting = not row and not snapshot and loading
    self.loadingView:set(waiting and L.activityReading or nil)
    self.empty:SetShown(row == nil and not waiting)
    Theme.setText(self.empty, read and L.activityEmpty or L.activityUnavailable)
    if not row then
        return
    end
    self.group:SetShown(row.activity ~= nil)
    self.walk:SetShown(self.inside)
    self.event:SetShown(self.key ~= nil and addon.CalendarPlan.allowed(self.core, self.key))
    -- One gold button: the group from outside, the guide of the way inside.
    Theme.styleButton(self.group, self.inside and "secondary" or "primary")
    addon.FollowButton.set(self.follow, self.key and addon.Guides.id("dungeon", self.key) or nil)
    local entrance = self.key ~= nil
        and addon.DungeonEntrance.data(self.key) ~= nil
        and addon.DungeonLootModel.current(self.core.platform) ~= self.key
        and addon.Navigation.canOpenMap(self.core.platform) == true
    local two = entrance and addon.DungeonEntrance.other(self.key) ~= nil
    self.map:SetShown(entrance and not two)
    self.doors:SetShown(two and true or false)
    Theme.setText(self.title, Widgets.display(row.name))
    Theme.setText(self.subtitle, self:summary(row))
    self.heroArt:set(row)
    if self.key and self.routeKey ~= self.key then
        self.routeKey = self.key
        addon.BossPortrait.stock(self.core, self.key)
        self.route:set(self.key)
        self.mobs:SetShown(#addon.DungeonGuide.get(self.key).mobs > 0)
    end
    if self.key then
        self.details:setLoot(row)
        if self.quests.key ~= self.key then
            self.quests:open(self.key)
        else
            self.quests:read()
            self.quests:draw()
        end
    else
        self.details:set(row)
    end
    self.width = nil
    self:arrange(self.pane:GetWidth())
end

function View:arrange(width)
    if not self.selected or not width or width < 2 or self.width == width then
        return
    end
    self.width = width
    local right = 16
    for _, control in ipairs({ self.walk, self.group, self.event, self.map, self.doors }) do
        if control:IsShown() then
            control:ClearAllPoints()
            control:SetPoint("BOTTOMRIGHT", -right, 16 + (self.map:GetHeight() - control:GetHeight()) / 2)
            right = right + control:GetWidth() + 10
        end
    end
    local room = width - right - 34
    Theme.font(self.title, Theme.textWidth(self.title, 14) > room and "page" or "banner")
    self.title:SetWidth(room)
    -- A long line of facts goes on two rows, and the name rises with it.
    local lines = Theme.textWidth(self.subtitle, 7) > room and 2 or 1
    self.subtitle:SetWordWrap(lines > 1)
    self.subtitle:SetWidth(room)
    self.title:SetPoint("BOTTOMLEFT", 20, lines > 1 and 48 or 34)
    self:place()
end

-- The names of the chapters with how much each one holds.
function View:placeChapters()
    local better = #self.upgrades:best(self.key, self.selected)
    local quests = #(self.quests.quests or {})
    local names = L.dungeonChapters
    self.strip:set({
        { "bosses", names.bosses, #self.route.stops },
        { "quests", names.quests, quests > 0 and quests or nil },
        { "loot", names.loot, better > 0 and better or nil },
    }, self.chapter)
    self.strip:arrange(self.width)
end

-- What is under the picture: the chapter on screen, or the quests of an
-- expedition without chapters.
function View:place()
    if not self.width then
        return
    end
    local chapter = self.key and (self.chapter or "bosses") or nil
    self.chapter = chapter or self.chapter
    self.strip:SetShown(chapter ~= nil)
    local top = heroHeight + gap + (chapter and Parts.chaptersHeight + gap or 0)
    self.body:SetPoint("TOPLEFT", 0, -top)
    if chapter then
        self:placeChapters()
    end
    self.questHost:SetShown(chapter == "quests")
    self.scroll:SetShown(chapter ~= "quests")
    self.bosses:SetShown(chapter == "bosses")
    self.lower:SetShown(chapter ~= "bosses" and chapter ~= "quests")
    if chapter == "quests" then
        self.quests:arrange(self.width)
        self.quests:refresh()
    elseif chapter == "bosses" then
        self:placeBosses(self.width - 22)
    else
        self:placeLower()
    end
end

function View:placeBosses(width)
    local best, total = {}, 0
    for _, item in ipairs(self.upgrades:best(self.key, self.selected)) do
        best[item.id], total = true, total + 1
    end
    local height = self.route:arrange(width, function(items)
        local count = 0
        for _, id in ipairs(items) do
            count = count + (best[id] and 1 or 0)
        end
        return count
    end)
    self.way:ClearAllPoints()
    self.mobs:SetPoint("TOPRIGHT", 0, -2)
    if self.mobs:IsShown() then
        self.way:SetPoint("RIGHT", self.mobs, "LEFT", -8, 0)
    else
        self.way:SetPoint("TOPRIGHT", 0, -2)
    end
    local taken = self.mobs:GetWidth() + self.way:GetWidth() + 24
    local legend = 24 + 29 + Theme.textWidth(self.legend.name, 6)
    self.legend:SetShown(total > 0 and Theme.textWidth(self.routeTitle, 10) + legend + taken <= width)
    self.bosses:SetSize(width, routeTop + height)
    self.scroll.content:SetSize(width, routeTop + height + 8)
end

function View:placeLower()
    if self.width and self.lower:IsShown() then
        self.lower:SetPoint("TOPLEFT")
        self.details:arrange(self.width - 22)
        self.scroll.content:SetSize(self.width - 22, (self.lower:GetHeight() or 0) + 8)
    end
end
