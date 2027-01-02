local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Catalogue, Quests, Head = addon.DungeonCatalogue, addon.DungeonQuests, addon.DungeonHead
-- Dungeon › a dungeon › Missioni: the quests in the order they are done, and
-- the page of one: its steps with where to go on the left, what it gives and
-- who has it on the right. The rows and the steps come from DungeonQuests.
local View = {}
View.__index = View
addon.DungeonQuestsView = View

local headHeight, iconSize, iconsShown = 74, 30, 4
local twoColumns, columnGap = 680, 30
local rewardHeight = 44
-- Seconds between two readings of the journal and of the party.
local reading = 2

local tones = {
    ready = colors.successText,
    active = colors.goldTitle,
    offer = colors.text,
    waiting = colors.muted,
    done = colors.successText,
}

local function plain(parent, style, color, wrap)
    local region = Theme.text(parent, style, color)
    region:SetWordWrap(wrap == true)
    return region
end

local function quality(id)
    return Theme.qualityColor(Theme.itemQuality(id))
end

-- An item icon with its tooltip; the edge is gold when it improves.
local function rewardIcon(parent, size)
    local icon = CreateFrame("Button", nil, parent)
    icon:SetSize(size, size)
    local inset = Theme.pictureInset(size)
    Widgets.itemIcon(icon, size - 2 * inset, inset)
    icon.edges = Theme.roundLine(icon, colors.divider, size, "OVERLAY")
    return icon
end

--- go: the navigation between the pages of a dungeon (UI.dungeonPages). With
--- `heading` nil it is the list alone, over the whole `frame`: the chapter
--- Missioni of the page of a dungeon, where a quest opens its page.
function View.new(core, frame, heading, go)
    local pane = CreateFrame("Frame", nil, frame)
    if heading then
        pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
        pane:SetPoint("BOTTOMRIGHT", -22, 18)
    else
        pane:SetAllPoints()
    end
    local self = setmetatable({
        core = core,
        pane = pane,
        go = go,
        upgrades = addon.DungeonUpgrades.of(core),
        requested = {},
        chapter = heading == nil,
    }, View)
    self:buildList()
    if not self.chapter then
        self:buildDetail()
    end
    pane:HookScript("OnSizeChanged", function(_, width)
        if not self.chapter and width ~= self.width then
            self.width = width
            self:draw()
        end
    end)
    return self
end

function View:buildList()
    local list = CreateFrame("Frame", nil, self.pane)
    list:SetAllPoints()
    self.list = list
    self.title = plain(list, "banner", colors.goldBright)
    self.title:SetPoint("TOPLEFT", 0, -4)
    self.count = plain(list, "body", colors.secondary)
    self.count:SetPoint("TOPLEFT", 0, -38)
    self.bar = Theme.progress(list, 5, colors.gold)
    self.bar:SetPoint("TOPLEFT", 0, -58)
    self.lead = Theme.actionButton(list, "primary", L.dungeonQuestLead, 190, function()
        if self.nextTake then
            self:openPlace(self.nextTake)
        end
    end, 34)
    self.lead:SetWidth(math.ceil(Theme.textWidth(self.lead.label, 7)) + 34)
    self.lead:SetPoint("TOPRIGHT", 0, -10)
    Theme.hint(self.lead, function()
        return L.dungeonQuestLead, { self.nextTake and self.nextTake.title }
    end)
    self.table = addon.ListTable.new(list, {
        headless = true,
        rowHeight = 50,
        lead = 14,
        trail = 24,
        columns = {
            { key = "name", share = 1, meta = true },
            { key = "icons", width = iconsShown * (iconSize + 5), from = 560 },
            { key = "gain", width = 120, from = 760, right = true, color = colors.successText },
            { key = "state", width = 126, right = true, style = "meta" },
        },
        build = function(row)
            row.icons = {}
            for index = 1, iconsShown do
                row.icons[index] = rewardIcon(row, iconSize)
            end
            row.edge = Theme.rectangle(row, colors.gold, "ARTWORK")
            row.edge:SetPoint("TOPLEFT", 0, -6)
            row.edge:SetPoint("BOTTOMLEFT", 0, 6)
            row.edge:SetWidth(3)
            row.arrow = Theme.icon(row, "right", 14, colors.muted)
            row.arrow:SetPoint("RIGHT", -2, 0)
        end,
        draw = function(row, entry)
            self:drawRow(row, entry)
        end,
        onClick = function(entry)
            self:choose(entry.id)
        end,
    })
    self.table.frame:SetPoint("TOPLEFT", 0, -headHeight)
    self.table.frame:SetPoint("BOTTOMRIGHT")
    self.empty = plain(list, "body", colors.muted, true)
    self.empty:SetPoint("TOPLEFT", 0, -headHeight - 8)
    self.empty:SetPoint("RIGHT")
    self.empty:SetText(L.dungeonQuestEmpty)
    if self.chapter then
        -- Name and count are on the page around it: here only whether it is time
        -- to look for a group. The gold is of the band.
        self.title:Hide()
        self.count:Hide()
        self.bar:Hide()
        Theme.styleButton(self.lead, "secondary")
        self.ready = addon.ActivityDetails.new(list, self.core.platform)
    end
end

function View:buildDetail()
    local detail = CreateFrame("Frame", nil, self.pane)
    detail:SetAllPoints()
    detail:Hide()
    self.detail = detail
    self.name = plain(detail, "banner", colors.goldBright)
    self.name:SetPoint("TOPLEFT", 0, -4)
    self.meta = plain(detail, "body", colors.secondary)
    self.meta:SetPoint("TOPLEFT", 0, -40)
    self.next = Theme.iconButton(detail, "right", L.dungeonNext, 34, function()
        self:step(1)
    end)
    self.next:SetPoint("TOPRIGHT", 0, -10)
    self.previous = Theme.iconButton(detail, "left", L.dungeonPrevious, 34, function()
        self:step(-1)
    end)
    self.previous:SetPoint("RIGHT", self.next, "LEFT", -6, 0)
    self.journal = Theme.actionButton(detail, "secondary", L.activityOpenQuest, 130, function()
        addon.Navigation.openQuest(self.core.platform, self.quest)
    end, 34)
    self.journal:SetWidth(math.ceil(Theme.textWidth(self.journal.label, 7)) + 30)
    self.journal:SetPoint("RIGHT", self.previous, "LEFT", -12, 0)
    self.scroll = Widgets.scrollFrame(detail)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT", 0, -headHeight)
    self.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    local content = self.scroll.content
    self.stepsTitle = plain(content, "bar", colors.goldTitle)
    self.stepsTitle:SetText(L.dungeonQuestSteps)
    self.stepsTitle:SetPoint("TOPLEFT", 0, -4)
    self.steps = addon.StepList.new(content)
    self.schemes = CreateFrame("Frame", nil, content)
    self.schemeBlocks = addon.GuideBlocks.new(self.core, self.schemes)
    self.side = CreateFrame("Frame", nil, content)
    self.sideBlocks = addon.GuideBlocks.new(self.core, self.side)
end

--- The path of the bar: the dungeon, its quests and maybe one of them.
function View:shellPath()
    if not self.key then
        return nil
    end
    local quest = self:row(self.quest)
    local path = Head.path(self.core.platform, self.go, self.key, {
        text = L.dungeonQuestTitle,
        open = quest and function()
            self.go.quests(self.key)
        end or nil,
    })
    if quest then
        path[#path + 1] = {
            text = quest.title,
            menu = function()
                local rows = {}
                for _, row in ipairs(self.quests) do
                    rows[#rows + 1] = {
                        text = row.title,
                        info = row.state,
                        selected = row == quest,
                        open = function()
                            self:choose(row.id)
                        end,
                    }
                end
                return rows
            end,
        }
    end
    return path
end

--- Opens the quests of a dungeon, or the page of one of them.
function View:open(key, quest)
    if not Catalogue.lootGroups(key) then
        return
    end
    self.key, Catalogue.chosen = key, key
    self:read()
    self:choose(quest)
end

function View:row(id)
    for _, row in ipairs(self.quests or {}) do
        if row.id == id then
            return row
        end
    end
end

-- A quest that is not in the list, finished or a prequest, has its page too.
function View:choose(id)
    if id and self.chapter then
        return self.go.quests(self.key, id)
    end
    local row = id and (self:row(id) or self:lone(id))
    self.quest = row and id or nil
    self:readParty()
    if self.scroll then
        self.scroll:SetVerticalScroll(0)
    end
    if not row then
        self.table.scroll:SetVerticalScroll(0)
    end
    self:draw()
    if self.onTab then
        self.onTab()
    end
end

function View:lone(id)
    local entry = self.who and addon.DungeonPlan.quest(self.core.platform, self.key, self.who, id)
    if entry then
        local row = Quests.single(self.core.platform, entry)
        self.quests[#self.quests + 1] = row
        return row
    end
end

function View:step(by)
    for index, row in ipairs(self.quests) do
        if row.id == self.quest then
            return self:choose(self.quests[(index + by - 1) % #self.quests + 1].id)
        end
    end
end

function View:readParty()
    self.with, self.without = nil, nil
    if self.quest then
        self.with, self.without = Quests.party(self.core.platform, self.quest)
    end
end

-- Reads the journal again; true when something on the page changed.
function View:read()
    local plan
    plan, self.who = Quests.plan(self.core, self.key)
    plan = self.given and self.given() or plan
    self.plan = plan
    self.rows, self.quests = Quests.rows(self.core.platform, plan)
    self.items, self.nextTake = {}, nil
    local marks = { self.key }
    for _, row in ipairs(self.quests) do
        marks[#marks + 1] = row.id .. row.state .. (row.about or "")
        for _, objective in ipairs(row.entry.objectives or {}) do
            marks[#marks + 1] = objective.text
        end
        for _, reward in ipairs(row.rewards) do
            self.items[#self.items + 1] = reward.id
        end
        local first = row.entry.first or row.entry
        if
            not self.nextTake
            and not first.needs
            and not row.entry.stage
            and not row.entry.within
            and not row.entry.minimum
        then
            local place = first.start and first.start.map
            self.nextTake = place and row.tone ~= "waiting" and first
                or place and row.entry.first and first
                or nil
        end
    end
    if self.nextTake then
        self.nextTake = setmetatable(
            { title = Widgets.display(self.nextTake.name) },
            { __index = self.nextTake }
        )
    end
    if self.quest and not self:row(self.quest) and not self:lone(self.quest) then
        self.quest = nil
    end
    self:readParty()
    marks[#marks + 1] = table.concat(self.with or {}, ",") .. "/" .. table.concat(self.without or {}, ",")
    local state = table.concat(marks, "|")
    local changed = self.marks ~= state
    self.marks, self.at = state, self.core.platform:time() or 0
    return changed
end

function View:refresh()
    if not self.key then
        local key = Catalogue.chosen
            or addon.DungeonLootModel.start(self.core, addon.DungeonUpgrades.of(self.core):member())
        return self:open(key)
    end
    local now = self.core.platform:time() or 0
    local changed = (now < self.at or now >= self.at + reading) and self:read()
    if #self.items > 0 and self.upgrades:measure(self.items) then
        changed = true
    end
    if not self.chapter and self.width ~= self.pane:GetWidth() then
        self.width, changed = self.pane:GetWidth(), true
    end
    if changed then
        self:draw()
    end
    addon.BossPortrait.settle(self.core.platform)
end

function View:itemInfoUpdated(id, available)
    if available and self.requested[id] then
        self.requested[id] = nil
        self:draw()
    end
end

function View:itemName(id)
    local platform = self.core.platform
    local name = addon.NameCatalog.itemName(platform, id)
    if not name and self.requested[id] == nil then
        self.requested[id] = true
        platform:read(platform.api.C_Item and platform.api.C_Item.RequestLoadItemDataByID, id)
    end
    return name and Widgets.display(name) or L.activityLootItemLoading
end

-- How much an item improves the character, in words; nil when it does not.
function View:gain(id)
    local value = self.upgrades.values[id]
    if not value then
        return nil
    end
    return addon.ComparisonPresentation.brief(value)
end

--- Leads to where the quest is taken, done or handed in (Navigation).
function View:openPlace(entry)
    -- Who stands inside a dungeon: the way to its door.
    local place = Quests.place(entry)
    if place and place.inside and self.go.enter(place.inside) then
        return
    end
    local npc = entry.start and entry.start.npc
    addon.Navigation.openQuestPlace(
        self.core.platform,
        entry.id,
        entry.start,
        nil,
        npc and Widgets.display(addon.GameNames.npc(npc))
    )
end

function View:drawRow(row, entry)
    local heading = entry.heading ~= nil
    row.arrow:SetShown(not heading)
    row.edge:SetShown(not heading)
    local place = self.table.places.icons
    local best
    for index, icon in ipairs(row.icons) do
        local reward = not heading and entry.rewards[index]
        local gain = reward and self:gain(reward.id)
        best = best or gain
        icon:SetShown(reward and place and true or false)
        if reward and place then
            Widgets.setItem(icon, reward.id)
            Theme.setOutline(icon.edges, gain and colors.gold or colors.divider)
            icon:SetPoint("LEFT", row, "LEFT", place.x + (index - 1) * (iconSize + 5), 0)
        end
    end
    if heading then
        return
    end
    row.edge:SetColorTexture(unpack(tones[entry.tone]))
    row:put("name", entry.title, entry.tone == "waiting" and colors.muted or colors.text, entry.about)
    row:put("gain", best and L.dungeonQuestGain:format(best) or "")
    row:put("state", entry.state, tones[entry.tone])
end

function View:draw()
    if not self.rows or not self.width or self.width < 2 then
        return
    end
    local row = self:row(self.quest)
    self.list:SetShown(row == nil)
    if self.detail then
        self.detail:SetShown(row ~= nil)
    end
    if row then
        self:drawDetail(row)
    else
        self:drawList()
    end
end

--- The room of the chapter, told by the page around it.
function View:arrange(width)
    if self.width ~= width then
        self.width = width
        self:draw()
    end
end

--- Without its name and the buttons beside it, which the page of the joystick has
--- on top of it (PadOver.lua).
function View:bare(on)
    if self.bared ~= on then
        self.bared = on
        for _, region in ipairs({ self.title, self.count, self.name, self.meta }) do
            region:SetShown(not on)
        end
        self.scroll:SetPoint("TOPLEFT", 0, on and 0 or -headHeight)
        self:draw()
    end
end

-- The list as a chapter: the strip on top, the button beside it, the rows.
function View:drawChapter()
    local lead = self.nextTake ~= nil and addon.Navigation.canOpenMap(self.core.platform) == true
    local width = self.width - (lead and self.lead:GetWidth() + 12 or 0)
    self.lead:SetShown(lead)
    self.ready:setReadiness(self.plan)
    self.ready:arrange(width)
    local top = math.max(self.ready.top, lead and 46 or 0)
    self.lead:SetPoint("TOPRIGHT", 0, -math.max(0, (top - 12 - 34) / 2))
    self.table.frame:SetPoint("TOPLEFT", 0, -top)
    self.empty:SetPoint("TOPLEFT", 0, -top - 8)
    self.empty:SetShown(#self.rows == 0)
    self.table:set(self.rows)
end

function View:drawList()
    if self.chapter then
        return self:drawChapter()
    end
    local plan = self.plan
    Theme.setText(
        self.title,
        L.dungeonQuestOf:format(Widgets.display(Catalogue.name(self.core.platform, self.key)))
    )
    Theme.setText(self.count, plan.total > 0 and L.planProgress:format(plan.taken, plan.total) or "")
    self.bar:SetShown(plan.total > 0 and not self.bared)
    local lead = self.nextTake ~= nil and addon.Navigation.canOpenMap(self.core.platform)
    self.lead:SetShown(lead and true or false)
    local room = self.width - (lead and self.lead:GetWidth() + 20 or 0)
    self.title:SetWidth(room)
    self.bar:SetWidth(math.min(room, 260))
    if plan.total > 0 then
        Theme.setProgress(self.bar, plan.taken / plan.total, math.min(room, 260))
    end
    self.empty:SetShown(#self.rows == 0)
    self.table:set(self.rows)
end

-- What the buttons of a step do, the first one the useful one.
function View:actions(step, entry)
    local platform, list = self.core.platform, {}
    local mapped = addon.Navigation.canOpenMap(platform)
    local function add(caption, action)
        list[#list + 1] = { caption, action }
    end
    local go = step.place and step.place.inside and L.dungeonQuestGate or L.dungeonQuestGo
    if step.quest then
        if mapped and step.quest.now and step.place then
            add(go, function()
                self:openPlace(step.quest)
            end)
        end
        add(L.dungeonQuestOpen, function()
            self:choose(step.quest.id)
        end)
    elseif step.kind == "need" then
        local need = step.need
        if need.dungeon then
            add(L.dungeonQuestGate, function()
                self.go.enter(need.dungeon)
            end)
        elseif need.faction then
            add(L.dungeonQuestOpen, function()
                self.go.reputation(need.faction)
            end)
        elseif need.quest and mapped then
            add(L.dungeonQuestGo, function()
                addon.Navigation.openQuestPlace(platform, need.quest)
            end)
        end
    elseif step.kind == "take" then
        if mapped and entry.start and entry.start.map then
            local later = entry.before and #entry.before > 0
            add(later and L.planMap or go, function()
                self:openPlace(entry)
            end)
        end
    elseif step.kind == "hand" then
        local place = step.place
        if mapped and place and entry.stage == "ready" then
            add(go, function()
                self:openPlace(entry)
            end)
        elseif mapped and place then
            add(L.planMap, function()
                addon.Navigation.openMap(platform, place.map, place.x, place.y)
            end)
        end
    elseif entry.stage == "active" and entry.map and mapped then
        -- Done out in the world.
        add(L.dungeonQuestGo, function()
            self:openPlace(entry)
        end)
    end
    if step.boss then
        add(L.dungeonGuideOpen, function()
            self.go.guide(step.boss.key, step.boss.group)
        end)
    end
    return list
end

function View:placeSteps(row, width, top)
    local entry = row.entry
    if Catalogue.quest(row.id) or addon.DungeonData.steps[row.id] then
        entry = self.who and addon.DungeonPlan.quest(self.core.platform, self.key, self.who, row.id) or entry
    end
    local steps, left = Quests.steps(self.core.platform, entry)
    local current
    for index, step in ipairs(steps) do
        if step.state ~= "done" then
            local actions = self:actions(step, entry)
            if not current then
                current, step.buttons = index, actions
                step.note = step.note or L.stepNext
            else
                step.side = actions[1]
            end
        end
    end
    self.shown = steps
    return self.steps:draw(steps, width, 0, top, current), left, entry
end

local function newReward(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(rewardHeight)
    row.icon = rewardIcon(row, 36)
    row.icon:SetPoint("LEFT", 0, 0)
    row.name = plain(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 46, -6)
    row.about = plain(row, "meta", colors.muted)
    row.about:SetPoint("TOPLEFT", 46, -24)
    return row
end

local function newFact(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(24)
    row.name = plain(row, "body", colors.secondary)
    row.name:SetPoint("LEFT")
    row.value = plain(row, "body", colors.text)
    row.value:SetPoint("RIGHT")
    row.value:SetJustifyH("RIGHT")
    row.rule = Theme.line(row, "BOTTOM", colors.divider)
    return row
end

function View:sideReward(reward)
    local blocks = self.sideBlocks
    local row = blocks:block("reward", newReward)
    local gain = self:gain(reward.id)
    row:SetWidth(blocks.width)
    row.name:SetWidth(blocks.width - 46)
    row.about:SetWidth(blocks.width - 46)
    Widgets.setItem(row.icon, reward.id)
    Theme.setOutline(row.icon.edges, gain and colors.gold or colors.divider)
    Theme.setText(row.name, self:itemName(reward.id))
    row.name:SetTextColor(unpack(quality(reward.id)))
    Theme.setText(row.about, gain and L.dungeonQuestGain:format(gain) or "")
    row.about:SetTextColor(unpack(gain and colors.successText or colors.muted))
    blocks.y = blocks.y + rewardHeight
end

function View:sideFact(name, value, color)
    local blocks = self.sideBlocks
    local row = blocks:block("fact", newFact)
    row:SetWidth(blocks.width)
    Theme.setText(row.name, name)
    Theme.setText(row.value, value)
    row.value:SetTextColor(unpack(color or colors.text))
    row.value:SetWidth(math.max(40, blocks.width - math.ceil(Theme.textWidth(row.name, 7)) - 12))
    blocks.y = blocks.y + 28
end

function View:drawSide(row, entry, width, left)
    local blocks, platform = self.sideBlocks, self.core.platform
    blocks:begin(width, 0)
    blocks.y = 0
    local guide = Quests.guide(row.id)
    if #left > 0 then
        blocks:title(L.dungeonQuestJournal)
        for _, objective in ipairs(left) do
            local text = Widgets.display(addon.GameNames.objective(row.id, objective.text))
            blocks:step(
                text,
                nil,
                objective.done and "stack" or "arrow",
                objective.done and colors.success or nil
            )
        end
    end
    local _, xp = Quests.facts(platform, entry)
    if #row.rewards > 0 or xp then
        blocks:title(L.dungeonQuestRewards)
        for _, choice in ipairs({ false, true }) do
            local told = false
            for _, reward in ipairs(row.rewards) do
                if (reward.choice == true) == choice then
                    if choice and not told then
                        blocks:text(L.dungeonQuestChoice, true)
                        told = true
                    end
                    self:sideReward(reward)
                end
            end
        end
        if xp then
            self:sideFact(L.dungeonQuestExperience, (addon.ComparisonPresentation.number(xp, 0)))
        end
    end
    if self.with then
        blocks.y = blocks.y + 8
        blocks:title(L.dungeonQuestParty)
        if #self.with > 0 then
            self:sideFact(L.dungeonQuestWith, table.concat(self.with, ", "), colors.successText)
        end
        if #self.without > 0 then
            self:sideFact(L.dungeonQuestWithout, table.concat(self.without, ", "), colors.goldTitle)
            if Quests.shareable(platform, entry) then
                blocks:text(L.dungeonQuestShare, true)
            end
        end
    end
    if guide and #guide.warnings > 0 then
        blocks.y = blocks.y + 8
        blocks:title(L.dungeonQuestWarning)
        for _, warning in ipairs(guide.warnings) do
            blocks:step(warning, nil, "watch")
        end
    end
    blocks:finish()
    return blocks.y
end

-- The zone of the next step, and that of the giver when it is another one.
function View:drawZones()
    local blocks, platform = self.schemeBlocks, self.core.platform
    local places = Quests.spots(platform, self.shown)
    local zones = addon.ClassGuideQuestsMap.zones(places)
    for _, place in ipairs(places) do
        place.number = place.step
    end
    local function draw(zone)
        local name = addon.NameCatalog.zoneName(platform, zone.map)
        blocks:title(L.dungeonQuestWhere:format(name and Widgets.display(name) or ""))
        local pane = blocks:block("zone", function(parent)
            return addon.ClassGuideQuestsMap.new(parent).pane
        end)
        blocks.y = blocks.y
            + pane.map:set(platform, zone, function(place)
                return place.name
            end, blocks.width)
            + 8
    end
    if #zones == 2 and blocks.width >= 560 then
        blocks:split(0.5, 20, function()
            draw(zones[1])
        end, function()
            draw(zones[2])
        end)
    else
        for _, zone in ipairs(zones) do
            draw(zone)
        end
    end
    return #zones
end

function View:drawSchemes(id, width)
    local blocks = self.schemeBlocks
    blocks:begin(width, 0)
    local zones = self:drawZones()
    local drawings = Quests.drawings(id)
    for _, scheme in ipairs(drawings) do
        blocks:title(
            scheme.title
                    and (scheme.key ~= self.key and L.dungeonQuestSchemeOf:format(
                        Widgets.display(Catalogue.name(self.core.platform, scheme.key)),
                        scheme.title
                    ) or scheme.title)
                or L.dungeonQuestScheme
        )
        local journal = Catalogue.lootGroups(scheme.key)
        blocks:drawing(scheme.drawing, nil, function(boss)
            for _, group in ipairs(journal.groups) do
                if group.id == boss and group.kind == "boss" then
                    return group
                end
            end
        end, function(group)
            self.go.guide(scheme.key, group)
        end)
    end
    blocks:finish()
    self.schemes:SetShown(#drawings + zones > 0)
    return #drawings + zones > 0 and blocks.y or 0
end

function View:drawDetail(row)
    local width = self.width - 14
    local taken = 34 * 2 + 6
    self.scroll.content:SetWidth(width)
    local split = width >= twoColumns
    local side = split and math.max(230, math.floor(width * 0.3)) or width
    local main = split and width - side - columnGap or width
    local bottom, left, entry = self:placeSteps(row, main, 34)
    local platform = self.core.platform
    local onQuest = (entry.stage == "active" or entry.stage == "ready")
        and type(platform.api.QuestMapFrame_OpenToQuestDetails) == "function"
    self.onQuest = onQuest
    self.journal:SetShown(onQuest and not self.bared)
    if onQuest then
        taken = taken + 12 + self.journal:GetWidth()
    end
    self.next:SetShown(#self.quests > 1 and not self.bared)
    self.previous:SetShown(#self.quests > 1 and not self.bared)
    local room = math.max(80, self.width - taken - 16)
    Theme.setText(self.name, row.title)
    Theme.font(self.name, "banner")
    if Theme.textWidth(self.name, 14) > room then
        Theme.font(self.name, "page")
    end
    self.name:SetWidth(room)
    self.meta:SetWidth(room)
    local level = Quests.facts(platform, entry)
    local facts = Catalogue.quest(row.id) or addon.DungeonData.steps[row.id]
    local parts = {}
    parts[#parts + 1] = level and L.dungeonQuestLevel:format(level) or nil
    parts[#parts + 1] = facts and facts.minimum and L.dungeonQuestFrom:format(facts.minimum) or nil
    parts[#parts + 1] = row.state
    Theme.setText(self.meta, table.concat(parts, " · "))
    if split then
        self.schemes:ClearAllPoints()
        self.schemes:SetPoint("TOPLEFT", 0, -bottom - 8)
        bottom = bottom + 8 + self:drawSchemes(row.id, main)
        self.side:ClearAllPoints()
        self.side:SetPoint("TOPLEFT", main + columnGap, 0)
        bottom = math.max(bottom, self:drawSide(row, entry, side, left))
    else
        -- In a small window what it gives comes before the maps.
        self.side:ClearAllPoints()
        self.side:SetPoint("TOPLEFT", 0, -bottom - 14)
        bottom = bottom + 14 + self:drawSide(row, entry, width, left)
        self.schemes:ClearAllPoints()
        self.schemes:SetPoint("TOPLEFT", 0, -bottom - 8)
        bottom = bottom + 8 + self:drawSchemes(row.id, width)
    end
    Widgets.fitScroll(self.scroll, bottom + 10)
end
