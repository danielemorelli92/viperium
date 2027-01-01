local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Catalogue, Mouse = addon.DungeonCatalogue, addon.DungeonGuideView
local Parts, Sheet, Diagram = addon.PadParts, addon.PadSheet, addon.DungeonGuideDiagram

-- A boss with the joystick: what the guide of the dungeon says, a chapter at a
-- time. First what to do, the role of the player before the others, with where
-- to stand beside it; then the abilities, the phases of who has them and the
-- loot. LT and RT go to the boss before and to the one after. The words come
-- from DungeonGuideView; here they are only placed.
local View = setmetatable({}, { __index = Mouse })
View.__index = View
addon.PadGuide = View

local side, besideList = 250, 3

-- The best piece for the player among those of the boss, with the way to its
-- comparison.
local function buildBetter(self, parent)
    local card = CreateFrame("Button", nil, parent)
    Theme.roundBox(card, colors.surface, colors.frame)
    card:SetScript("OnClick", function()
        self.go.upgrade(card.best.id)
    end)
    Widgets.itemIcon(card, 44, 14)
    card.itemIcon:ClearAllPoints()
    card.itemIcon:SetPoint("TOPLEFT", 14, -36)
    card.back = Theme.pictureEdge(card, card.itemIcon, colors.frame, 44)
    card.title = Theme.textLine(card, "panel", colors.goldTitle)
    card.title:SetPoint("TOPLEFT", 14, -11)
    Theme.setText(card.title, L.padGuide.better)
    card.name = Theme.text(card, "body", colors.text)
    card.name:SetWordWrap(true)
    card.name:SetPoint("TOPLEFT", 70, -36)
    card.text = Theme.textLine(card, "meta", colors.secondary)
    card.text:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -3)
    card.gain = Theme.textLine(card, "page", colors.successText)
    card.gain:SetPoint("BOTTOMLEFT", 14, 13)
    card.sign = Parts.sign(card, "PAD1")
    card.sign:SetSize(21, 21)
    card.see = Theme.textLine(card, "body", colors.text)
    card.see:SetPoint("BOTTOMRIGHT", -14, 15)
    Theme.setText(card.see, L.padGuide.see)
    card.sign:SetPoint("RIGHT", card.see, "LEFT", -6, 0)
    card:SetHeight(136)
    return card
end

--- The best piece of the boss known so far.
function View:best()
    local group, best = self.chosen.group, nil
    for _, id in ipairs(group and group.items or {}) do
        local value = self.upgrades.values[id]
        if value and (not best or (value.percent or 0) > (best.value.percent or 0)) then
            best = { id = id, value = value }
        end
    end
    return best
end

function View:drawBetter(x)
    local card, best = self.better, self:best()
    card:SetShown(best ~= nil)
    if not best then
        return
    end
    card.best, card.entry = best, best.id
    card:SetWidth(side)
    card:SetPoint("TOPLEFT", x, -10)
    local color = Theme.qualityColor(Theme.itemQuality(best.id))
    local name = addon.NameCatalog.itemName(self.core.platform, best.id)
    Widgets.setItem(card, best.id)
    card.back:SetColorTexture(unpack(color))
    card.name:SetWidth(side - 84)
    card.name:SetTextColor(unpack(color))
    Theme.setText(card.name, Widgets.display(name or L.activityLootItemLoading))
    local facts = Catalogue.itemFacts(self.core.platform, best.id)
    local slot = facts and addon.DungeonLootModel.slot(facts)
    Theme.setText(card.text, slot and Widgets.display(L.dungeonLootSlots[slot]) or "")
    Theme.setText(card.gain, addon.ComparisonPresentation.brief(best.value) or "")
    card.sign.draw(self.core.platform)
end

--- The chapters of a stop; the enemies have only one, the way through also its maps.
function View:chapterList()
    local stop, names = self.chosen, L.padGuide.chapters
    if stop.kind == "overview" then
        return self:hasMaps() and { { "do", names.way }, { "maps", names.maps } } or { { "do", names.way } }
    end
    if stop.kind ~= "boss" then
        return { { "do", names["do"] } }
    end
    local boss, list = stop.guide, { { "do", names["do"] } }
    if boss and boss.phases then
        list[#list + 1] = { "phases", names.phases }
    end
    if boss and boss.common[1] then
        list[#list + 1] = { "abilities", names.abilities }
    end
    if stop.group.items[1] then
        list[#list + 1] = { "loot", names.loot }
    end
    return list
end

-- What each role does, then the order of the fight and what to avoid; on the
-- right where to stand.
function View:layoutDo(boss, group)
    local blocks, mine, others = self.blocks, self:readRoles(boss)
    self:beside(function()
        blocks:title(L.dungeonGuideRoles)
        self:roleSteps(mine, #others > 0 and "own" or nil)
        self:roleSteps(others, #mine > 0 and "other" or nil)
        if boss.steps then
            blocks:title(L.dungeonGuideSteps)
            for index, step in ipairs(boss.steps) do
                blocks:step(step, index)
            end
        end
        if boss.mistakes then
            blocks:title(L.dungeonGuideMistakes)
            for _, mistake in ipairs(boss.mistakes) do
                blocks:step(mistake, nil, "watch", colors.danger)
            end
        end
    end, function()
        blocks:title(L.dungeonGuidePositions)
        self:drawing(boss.draw or boss.phases and boss.phases[1].draw or Diagram.scenes[boss.plan], group)
    end, 0.54)
end

function View:layoutPhases(boss, group)
    local blocks = self.blocks
    for _, phase in ipairs(boss.phases) do
        blocks:title(phase.title)
        self:beside(function()
            blocks:text(phase.text)
            for _, ability in ipairs(phase.abilities) do
                blocks:card(ability)
            end
        end, function()
            self:drawing(phase.draw, group)
        end)
    end
end

-- Up to three under each other, beside the best piece of the boss; more of them
-- on two columns, so that they stay on one screen.
function View:layoutAbilities(list)
    local blocks = self.blocks
    local function card(ability)
        blocks:card(ability)
    end
    if #list > besideList then
        return blocks:grid(list, 2, 12, card)
    end
    local whole = blocks.width
    blocks.width = self:best() and whole - side - 24 or whole
    blocks:grid(list, 1, 12, card)
    self:drawBetter(blocks.x + blocks.width + 24)
    blocks.width = whole
    if self.better:IsShown() then
        blocks.y = math.max(blocks.y, 10 + self.better:GetHeight() + 6)
    end
end

function View:layoutChapter(stop)
    local blocks, boss = self.blocks, stop.guide
    if stop.kind == "overview" then
        return self:layoutOverview()
    elseif stop.kind == "mobs" then
        return blocks:grid(self.guide.mobs, 2, 12, function(mob)
            blocks:card(mob)
        end)
    elseif self.chapter == "loot" then
        blocks.y = self.loot:draw({ stop.group }, blocks.width, 0)
    elseif not boss then
        blocks:text(L.dungeonGuideMissingText)
    elseif self.chapter == "phases" then
        self:layoutPhases(boss, stop.group)
    elseif self.chapter == "abilities" then
        self:layoutAbilities(boss.common)
    else
        self:layoutDo(boss, stop.group)
    end
end

-- X: company for this dungeon, or the guide that walks with who is already in it.
function View:answer(stop)
    local key = self.key
    if stop.kind == "overview" and addon.DungeonWalkHud.offered(self.core.platform, key) then
        return self.sheet:answer(L.dungeonWalk.open, function()
            self.go.walk(key)
        end)
    end
    local activity = self.core.groups:ready() and self:activity()
    self.sheet:answer(activity and L.activityOpenGroup or nil, function()
        self.go.group(activity)
    end)
end

-- The entry of the dungeon in the group finder of the client.
function View:activity()
    if not self.byDungeon then
        local member = self.upgrades:member()
        local rows = addon.SignalReader.dungeons(self.core.platform, member and member.level, true)
        self.byDungeon = rows and select(2, Catalogue.forActivities(self.core.platform, rows))
    end
    return self.byDungeon and self.byDungeon[self.key]
end

function View:layoutPage()
    local sheet, stop = self.sheet, self.chosen
    if not sheet.width or not self.key then
        return
    end
    local chapters, known = self:chapterList(), false
    for _, chapter in ipairs(chapters) do
        known = known or chapter[1] == self.chapter
    end
    self.chapter = known and self.chapter or chapters[1][1]
    local about = addon.DungeonHead.about(stop)
    local boss = stop.kind == "boss"
    local level = boss and stop.group.level and L.padGuide.level:format(stop.group.level)
    local place = stop.position and L.padGuide.place:format(stop.position, self.count)
    local top = sheet:head({
        title = stop.name,
        text = level and place and level .. " · " .. place or level or place or about,
        about = boss and about or nil,
        subject = addon.Art.dungeonSubject(self.key),
        before = self:neighbour(-1),
        stop = stop,
        after = self:neighbour(1),
    })
    sheet.chapters:set(chapters, self.chapter)
    local maps = stop.kind == "overview" and self.chapter == "maps"
    self:showMaps(maps)
    if maps then
        return self:layoutMaps()
    end
    self:answer(stop)
    sheet:place(top)
    local width = math.floor(sheet.width / Sheet.zoom)
    self.wide = true
    self.blocks:begin(width, 0)
    self.loot:hide()
    self.better:Hide()
    self:layoutChapter(stop)
    self.blocks:finish()
    sheet:sized(width, self.blocks.y + 6)
    self.measured = self:progress()
end

--- The chapter on screen stays while LT and RT go from a boss to the next.
function View:choose(stop)
    self.chosen = stop
    self.from = stop.kind ~= "overview" and self.from or nil
    -- Where the page of the dungeon goes back to.
    View.seen = { key = self.key, stop = stop }
    self.sheet:top()
    self:layoutPage()
    if self.onTab then
        self.onTab()
    end
end

--- Opens a dungeon on one of its stops, and on a chapter: "loot" from a piece.
function View:open(key, group, _, chapter)
    self.chapter, self.place, self.from = chapter or "do", nil, nil
    Mouse.open(self, key, group)
end

--- The path in the bar: the names of the bosses are on the page. From a stop of the maps
--- to its boss, or to another after it, B leads back to that stop.
function View:shellPath()
    if not self.key then
        return nil
    end
    local key, from = self.key, self.from
    local path = {
        {
            text = Widgets.display(Catalogue.name(self.core.platform, key)),
            open = function()
                self.go.dungeon(key)
            end,
        },
    }
    if from then
        path[2] = {
            text = from.name,
            open = function()
                self.chapter = "maps"
                self:choose(from)
            end,
        }
    end
    path[#path + 1] = { text = self.chosen.name }
    return path
end

-- How many pieces of the boss have their answer.
function View:progress()
    local count = 0
    for _, id in ipairs(self.chosen.group and self.chosen.group.items or {}) do
        count = count + (self.upgrades.values[id] ~= nil and 1 or 0)
    end
    return count
end

function View:refresh()
    if not self.key then
        local start = Catalogue.chosen or addon.DungeonLootModel.start(self.core, self.upgrades:member())
        self:open(start)
    end
    -- The boss on screen first, then the rest of the dungeon.
    local group = self.chosen.group
    local own = group and group.items or {}
    self.upgrades:measure(not self.upgrades:done(own) and own or Catalogue.equipment(self.key) or {})
    local drawn = self.chapter == "loot" or self.chapter == "abilities"
    -- A quest taken or done changes the map of the way through.
    local ways = self:readWays() and self.chosen.kind == "overview"
    if self.sheet:measure() or ways or drawn and (self.loot.pending or self:progress() ~= self.measured) then
        self:layoutPage()
    end
    addon.BossPortrait.settle(self.core.platform)
end

function View.new(core, frame, title, go)
    local self = setmetatable({ core = core, go = go, signed = true, routes = {} }, View)
    self.upgrades = addon.DungeonUpgrades.of(core)
    self.sheet = Sheet.new(core, frame, title, function(chapter)
        self.chapter = chapter
        self.sheet:top()
        self:layoutPage()
    end, function(step)
        self:choose(self:neighbour(step))
        return true
    end)
    self.pane = self.sheet.pane
    self.blocks = addon.GuideBlocks.new(core, self.sheet.content)
    self.loot = addon.PadLoot.new(core, self.sheet.content, go.upgrade)
    self.better = buildBetter(self, self.sheet.content)
    return self
end
