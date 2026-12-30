local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Catalogue, Plan = addon.DungeonCatalogue, addon.DungeonPlan
local Head, Picker = addon.DungeonHead, addon.DungeonPickerView
-- Dungeon › a dungeon: its picture with what it holds for the character, the
-- way through with a guide per boss, the quests to take and the best loot.
-- An expedition the client lists but the catalogue does not know shows only
-- its quests.
local View = {}
View.__index = View
addon.ActivitiesView = View

local heroHeight, gap = 150, 16
local artWidth = 320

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
    self.scroll = Widgets.scrollFrame(card)
    local content = self.scroll.content
    local hero = CreateFrame("Frame", nil, content)
    hero:SetPoint("TOPLEFT")
    hero:SetHeight(heroHeight)
    self.hero = hero
    self.heroArt = addon.ActivityDetails.artwork(hero, core.platform, artWidth, heroHeight)
    self.heroArt:ClearAllPoints()
    self.heroArt:SetAllPoints()
    local text = CreateFrame("Frame", nil, hero)
    text:SetAllPoints()
    text:SetFrameLevel(hero:GetFrameLevel() + 3)
    Theme.outline(text, colors.divider)
    self.title = Theme.text(text, "banner", colors.goldBright)
    self.title:SetPoint("BOTTOMLEFT", 20, 40)
    self.title:SetWordWrap(false)
    if self.title.SetShadowOffset then
        self.title:SetShadowColor(0, 0, 0, 1)
        self.title:SetShadowOffset(0, -2)
    end
    self.subtitle = Theme.text(text, "body", colors.railText)
    self.subtitle:SetPoint("BOTTOMLEFT", 20, 18)
    self.subtitle:SetWordWrap(false)
    self.group = Theme.actionButton(text, "primary", L.activityOpenGroup, 150, function()
        if self.selected and self.selected.activity then
            go.group(self.selected.activity)
        end
    end)
    self.map = Theme.actionButton(text, "secondary", L.entrance.go, 90, function()
        go.enter(self.key)
    end, 30)
    -- Stratholme has a second way in.
    self.otherDoor = Theme.actionButton(text, "secondary", "", 90, function()
        go.enter(self.key, 2)
    end, 30)
    for door, control in ipairs({ self.map, self.otherDoor }) do
        Theme.hint(control, function()
            return L.entrance.goTip, addon.DungeonEntrance.lines(self.key, door)
        end)
    end
    self.lootButton = Theme.actionButton(text, "secondary", L.activityOpenLoot, 100, function()
        go.loot(self.key)
    end)
    self.questsButton = Theme.actionButton(text, "secondary", L.dungeonQuestTitle, 100, function()
        go.quests(self.key)
    end)
    self.walk = Theme.actionButton(text, "secondary", L.dungeonWalk.open, 100, function()
        go.walk(self.key)
    end)
    Theme.hint(self.walk, L.dungeonWalk.openTip)
    self.follow = addon.FollowButton.new(text, core, 30)
    for _, control in ipairs({ self.group, self.walk, self.map, self.lootButton, self.questsButton }) do
        control:SetWidth(math.max(90, math.ceil(Theme.textWidth(control.label, 7)) + 30))
    end
    self.route = addon.DungeonRoute.new(content, core.platform, function(stop)
        go.guide(self.key, stop.group or stop.kind)
    end)
    self.routeTitle = Theme.text(content, "bar", colors.goldTitle)
    self.routeTitle:SetText(L.dungeonGuideRoute)
    self.routeHint = Theme.text(content, "body", colors.muted)
    self.routeHint:SetPoint("LEFT", self.routeTitle, "RIGHT", 12, -1)
    self.routeHint:SetText(L.dungeonRouteHint)
    self.lower = CreateFrame("Frame", nil, content)
    self.details = addon.ActivityDetails.new(self.lower, core.platform, function()
        return core.upgrades
    end)
    -- The rows of the quests open their page.
    self.details.openQuest = function(id)
        if self.key then
            go.quests(self.key, id)
        end
    end
    self.details.changed = function()
        self:placeLower()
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

--- The path shown in the bar: the list of dungeons and this one.
function View:shellPath()
    if not self.key then
        return { { text = L.navigationTabs.dungeonLoot, open = self.go.list } }
    end
    return Head.path(self.core.platform, self.go, self.key)
end

local function questCount(row)
    local plan = row.plan or Plan.with(nil, row)
    return plan.total + #plan.found, #plan.deliver
end

--- The line under the name: level, place, bosses, quests and upgrades.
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
        parts[#parts + 1] = Picker.bosses(self.key)
    elseif activity and activity.low > 0 and activity.high < 100 then
        parts[1] = L.signalLevelRange:format(activity.low, activity.high)
    elseif activity then
        parts[1] = addon.DungeonDraftView.range(activity.low, activity.high)
    end
    local left = entry and entry.low - (self.upgrades:level() or entry.low) or 0
    if left > 0 then
        parts[#parts + 1] = left == 1 and L.activityGoalOneLevel or L.activityGoalLevels:format(left)
    end
    local quests, ready = questCount(row)
    if ready > 0 then
        parts[#parts + 1] = L.activityReadyCount:format(ready)
    elseif quests > 0 then
        parts[#parts + 1] = quests == 1 and L.activityQuestOne or L.activityQuestCount:format(quests)
    end
    local better = self.key and #self.upgrades:best(self.key, row) or 0
    if better > 0 then
        parts[#parts + 1] = better == 1 and L.activityUpgradeOne or L.activityUpgradeCount:format(better)
    end
    return table.concat(parts, " · ")
end

--- Opens a dungeon of the catalogue.
function View:open(key)
    self.exactRecommendation, self.target = nil, nil
    self.key, Catalogue.chosen = key, key
    self.scroll:SetVerticalScroll(0)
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
        return self:open(target.dungeonKey)
    end
    self.exactRecommendation, self.key, self.target = nil, nil, target
    self:refresh()
    self:changed()
end

function View:itemInfoUpdated(id, available)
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
    self.lootButton:SetShown(self.key ~= nil)
    self.questsButton:SetShown(self.key ~= nil)
    self.walk:SetShown(self.inside)
    addon.FollowButton.set(self.follow, self.key and addon.Guides.id("dungeon", self.key) or nil)
    local entrance = self.key ~= nil
        and addon.DungeonEntrance.data(self.key) ~= nil
        and addon.DungeonLootModel.current(self.core.platform) ~= self.key
        and addon.Navigation.canOpenMap(self.core.platform) == true
    local other = entrance and addon.DungeonEntrance.other(self.key)
    self.map:SetShown(entrance)
    self.otherDoor:SetShown(other and true or false)
    if other then
        Theme.setText(self.otherDoor.label, other)
        self.otherDoor:SetWidth(math.ceil(Theme.textWidth(self.otherDoor.label, 7)) + 30)
    end
    Theme.setText(self.title, Widgets.display(row.name))
    Theme.setText(self.subtitle, self:summary(row))
    self.heroArt:set(row)
    if self.key and self.routeKey ~= self.key then
        self.routeKey = self.key
        addon.BossPortrait.stock(self.core, self.key)
        self.route:set(self.key)
    end
    self.details:set(row)
    self.width = nil
    self:arrange(self.pane:GetWidth())
end

-- The upper buttons stand on the quiet side of the picture, over the title. Where
-- the title rises under them they go to the right, over the subject.
function View:placeUpper(right)
    local from, to = right and "RIGHT" or "LEFT", right and "LEFT" or "RIGHT"
    local before
    for _, control in ipairs({ self.follow, self.map, self.otherDoor }) do
        control:ClearAllPoints()
        if before then
            control:SetPoint(from, before, to, right and -10 or 10, 0)
        else
            control:SetPoint("TOP" .. from, right and -16 or 20, -16)
        end
        before = control
    end
end

function View:arrange(width)
    if not self.selected or not width or width < 2 or self.width == width then
        return
    end
    self.width = width
    local inner = width - 22
    self.hero:SetWidth(inner)
    local right = 16
    local shown = { self.group, self.walk, self.questsButton, self.lootButton }
    for _, control in ipairs(shown) do
        if control:IsShown() then
            control:ClearAllPoints()
            control:SetPoint("BOTTOMRIGHT", -right, 16)
            right = right + control:GetWidth() + 10
        end
    end
    -- In a small window, or beside many buttons, the line of facts goes over them.
    local narrow = inner < 760 or Theme.textWidth(self.subtitle, 7) > inner - right - 40
    self:placeUpper(narrow)
    self.title:SetPoint("BOTTOMLEFT", 20, narrow and 80 or 40)
    self.subtitle:SetPoint("BOTTOMLEFT", 20, narrow and 60 or 18)
    self.title:SetWidth(narrow and inner - 40 or inner - right - 40)
    self.subtitle:SetWidth(narrow and inner - 40 or inner - right - 40)
    local y = heroHeight + gap
    local routed = self.key ~= nil
    self.routeTitle:SetShown(routed)
    self.routeHint:SetShown(routed)
    self.route.frame:SetShown(routed)
    if routed then
        self.routeTitle:SetPoint("TOPLEFT", 0, -y)
        self.route.frame:SetPoint("TOPLEFT", 0, -y - 32)
        local best = {}
        for _, item in ipairs(self.upgrades:best(self.key, self.selected)) do
            best[item.id] = true
        end
        local height = self.route:arrange(inner, function(items)
            local count = 0
            for _, id in ipairs(items) do
                count = count + (best[id] and 1 or 0)
            end
            return count
        end)
        y = y + 32 + height + 8
    end
    self.lower:SetPoint("TOPLEFT", 0, -y)
    self.lowerTop = y
    self:placeLower()
end

function View:placeLower()
    if self.width then
        self.details:arrange(self.width - 22)
        self.scroll.content:SetSize(self.width - 22, self.lowerTop + (self.lower:GetHeight() or 0) + 8)
    end
end
