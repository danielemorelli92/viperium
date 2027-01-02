local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, Steps = Theme.colors, addon.ItemSteps
-- The guide of one piece of equipment, over the page it was opened from: the
-- steps to get it on the left, what it gives and what a newcomer should know
-- on the right (ItemSteps).
local View = {}
View.__index = View
addon.ItemGuideView = View

local heroHeight, heroShort, shortPage = 124, 88, 500
local pad, columnGap, twoColumns = 20, 30, 680
local statHeight = 26
-- Seconds before the steps are read again: bags, quests and money change.
local redraw = 3
local negative = Theme.hex("#F2A08F")

local function line(parent, style, color, wrap)
    local region = Theme.text(parent, style, color)
    region:SetWordWrap(wrap == true)
    return region
end

local function shaded(region)
    if region.SetShadowOffset then
        region:SetShadowColor(0, 0, 0, 1)
        region:SetShadowOffset(0, -2)
    end
    return region
end

--- go = the ways the steps lead out of the page, by name (UI).
function View.new(core, parent, go)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints()
    frame:Hide()
    local self = setmetatable({ core = core, frame = frame, go = go, stats = {}, others = {} }, View)
    self.scroll = Widgets.scrollFrame(frame)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT")
    self.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    local content = self.scroll.content
    self.hero = addon.PageParts.band(content, core, heroHeight, 0.3)
    self.hero:SetPoint("TOPLEFT")
    local top = self.hero.top
    self.icon = Theme.itemSlot(top, 56)
    self.icon.compareTooltip = true
    self.kind = shaded(line(top, "body", colors.successText))
    self.name = shaded(line(top, "banner", colors.goldBright))
    self.gain = shaded(line(top, "body", colors.railText))
    self.follow = addon.FollowButton.new(top, core, 34)
    self.wish = Theme.actionButton(top, "primary", L.wish.want, 104, function()
        go.wish(self.id)
        self:refresh()
    end, 34)
    self.wish:SetPoint("RIGHT", self.follow, "LEFT", -10, 0)
    self.stepsTitle = line(content, "bar", colors.goldTitle)
    self.stepsTitle:SetText(L.itemGuideSteps)
    self.stepsCount = line(content, "body", colors.muted)
    self.stepsCount:SetPoint("LEFT", self.stepsTitle, "RIGHT", 12, -1)
    self.steps = addon.StepList.new(content)
    self.getTitle = line(content, "bar", colors.goldTitle)
    self.getTitle:SetText(L.itemGuideGet)
    self.statsHint = line(content, "body", colors.muted, true)
    self.statsHint:SetText(L.itemGuideStats)
    self.otherTitle = line(content, "bar", colors.goldTitle)
    self.otherTitle:SetText(L.itemGuideOther)
    self.brief = CreateFrame("Frame", nil, content)
    Theme.roundGround(self.brief, colors.surface)
    self.briefTitle = line(self.brief, "panel", colors.goldTitle)
    self.briefTitle:SetPoint("TOPLEFT", 14, -12)
    self.briefTitle:SetText(L.itemGuideBrief)
    self.briefText = line(self.brief, "body", colors.secondary, true)
    self.briefText:SetPoint("TOPLEFT", 14, -36)
    self.scroll:HookScript("OnSizeChanged", function()
        self:arrange()
    end)
    return self
end

--- Opens the guide of an item. `choice` is the one of the equipment page it
--- came from (EquipmentChoices), nil from anywhere else.
function View:open(id, choice, now)
    local again = self.id == id and self.frame:IsShown()
    if again and self.choice == choice and now >= self.at and now < self.at + redraw then
        return
    end
    self.id, self.choice, self.at = id, choice, now
    self.frame:Show()
    self:refresh()
    if not again then
        self.scroll:SetVerticalScroll(0)
    end
end

function View:close()
    self.id, self.choice = nil, nil
    self.frame:Hide()
end

--- The name of the open piece, for the bar.
function View:title()
    local item = self.choice and self.choice.result and self.choice.result.item
    local name = item and item.name and addon.GameNames.item(item.name)
        or addon.NameCatalog.itemName(self.core.platform, self.id)
    return name and Widgets.display(name) or L.pickerUnknownItem
end

local captions = {
    group = "equipmentCompanions",
    dungeon = "itemStepDungeonOpen",
    access = "itemStepAccessOpen",
    reputation = "itemStepReputation",
    profession = "guideOpenProfession",
    quest = "howToMap",
    map = "howToMap",
    source = "howToMap",
    order = "itemStepOrderOpen",
    wear = "equipmentWear",
}

-- The buttons of a step: only for the actions the page can do now.
function View:buttons(step)
    local list = {}
    for _, action in ipairs(step.actions or {}) do
        local name, target = action and action[1], action and action[2]
        local run = name and self.go[name]
        if run and target ~= nil and (not self.go.can or self.go.can(name, target, self.id)) then
            local caption = name == "choice"
                    and (target.action.gearListing and L.itemStepWriteAction or L.itemStepOrderAction)
                or action[3]
                or L[captions[name]]
            list[#list + 1] = {
                caption,
                function()
                    run(target, self.id, self.choice)
                end,
            }
        end
    end
    return list
end

-- What the piece gains; a bag, in places.
local function worth(slot, choice)
    local P = addon.ComparisonPresentation
    if slot == "bags" then
        return L.comparisonCapacity:format(P.points(choice.value))
    end
    return P.worth({ delta = choice.value, percent = choice.percent })
end

function View:refresh()
    if not self.id or not self.frame:IsShown() then
        return
    end
    local core, id, choice = self.core, self.id, self.choice
    -- A way without its source in the catalogue has no steps of its own.
    local first = choice and choice.ways[1]
    local ways = first and (first.who or type(first.data) == "table" and first.data.key) and choice.ways
        or nil
    local guide = Steps.read(core, id, ways)
    self.data = guide
    local way = guide.way
    Theme.setItemSlot(self.icon, id, choice and choice.link)
    Theme.setText(self.name, self:title())
    local effort = way and not guide.owned and L.equipmentEffort[way.effort]
    Theme.setText(self.kind, effort and L.itemGuideKind:format(effort) or L.navigationNames.equipment)
    local slot = choice and choice.slot or Steps.slot(core, id)
    local caption = slot and (L.equipmentSlots[slot] or addon.EquipmentBoard.slotName(core, slot))
    local gain = choice and choice.value and choice.value > 0 and not guide.owned
    Theme.setText(
        self.gain,
        guide.owned == "worn" and L.itemGuideWorn
            or guide.owned and L.itemGuideOwned
            or gain and L.itemGuideGain:format(caption or "", worth(slot, choice))
            or caption
            or ""
    )
    local subject = Steps.subject(core, id, way)
    local key = subject and (subject.dungeonKey or subject.file or subject.zone)
    if self.subject ~= key then
        self.subject = key
        self.hero.file = nil
        self.hero.art:set(subject)
    end
    addon.FollowButton.set(self.follow, addon.Guides.id("item", id))
    -- What the character has already is not something to look for.
    local listed = core.wishes and core.wishes:get(id) ~= nil
    self.wish:SetShown(
        addon.Wishes.enabled and self.go.wish ~= nil and core.wishes ~= nil and (listed or not guide.owned)
    )
    Theme.setText(self.wish, listed and L.wish.drop or L.wish.want)
    Theme.styleButton(self.wish, listed and "secondary" or "primary")
    Theme.setText(
        self.stepsCount,
        guide.done == 1 and L.itemGuideDoneOne:format(guide.total)
            or L.itemGuideDone:format(guide.done, guide.total)
    )
    for _, step in ipairs(guide.steps) do
        step.buttons = step.state ~= "done" and self:buttons(step) or nil
    end
    -- Only the next step has buttons: the others wait their turn.
    local seen
    for _, step in ipairs(guide.steps) do
        if step.state ~= "done" then
            step.buttons = not seen and step.buttons or nil
            seen = true
        end
    end
    self:renderSide(guide)
    self:arrange()
end

function View:renderSide(guide)
    local choice = self.choice
    local P = addon.ComparisonPresentation
    local changes = choice and choice.result and P.statChanges(choice.result) or {}
    self.statsHint:SetShown(#changes == 0)
    self.changes = changes
    for index = 1, math.max(#self.stats, #changes) do
        local change, row = changes[index], self.stats[index]
        if change and not row then
            row = {
                name = line(self.scroll.content, "body", colors.secondary),
                value = line(self.scroll.content, "body", colors.mint),
                rule = Theme.rectangle(self.scroll.content, colors.divider),
            }
            row.value:SetJustifyH("RIGHT")
            row.rule:SetHeight(1)
            self.stats[index] = row
        end
        for _, region in pairs(row) do
            region:SetShown(change ~= nil)
        end
        if change then
            Theme.setText(row.name, change.label)
            Theme.setText(row.value, P.amount(change.value))
            row.value:SetTextColor(unpack(change.value < 0 and negative or colors.mint))
        end
    end
    local texts = {}
    for index = 2, math.min(#guide.ways, 5) do
        local way = guide.ways[index]
        local place = addon.EquipmentChoices.place(self.core, self.id, way)
        local owned = way.kind == "bags" or way.kind == "bank"
        texts[#texts + 1] = { place, owned and "" or L.equipmentEffortShort[way.effort] }
    end
    self.otherCount = #texts
    self.otherTitle:SetShown(#texts > 0)
    for index = 1, math.max(#texts, #self.others) do
        local text, row = texts[index], self.others[index]
        if text and not row then
            row = {
                name = line(self.scroll.content, "body", colors.text),
                value = line(self.scroll.content, "meta", colors.gold),
            }
            row.value:SetJustifyH("RIGHT")
            self.others[index] = row
        end
        row.name:SetShown(text ~= nil)
        row.value:SetShown(text ~= nil)
        if text then
            Theme.setText(row.name, text[1])
            Theme.setText(row.value, text[2])
        end
    end
    local way = guide.way
    local kind = way and (way.kind == "artisan" and "recipe" or way.kind)
    if kind == "vendor" then
        local cost = addon.PieceCosts.read(self.core, self.id, way.data)
        kind = cost and cost.kind or way.effort ~= "now" and "unpriced" or kind
    end
    local text = kind and (way.raid and L.bis.detail.raidEffort or L.itemGuideKinds[kind])
    self.brief:SetShown(text ~= nil)
    Theme.setText(self.briefText, text or "")
end

function View:arrange()
    local width = self.scroll:GetWidth()
    if not self.data or not self.frame:IsShown() or type(width) ~= "number" or width < 100 then
        return
    end
    local content = self.scroll.content
    content:SetWidth(width)
    local short = (self.scroll:GetHeight() or 600) < shortPage
    local hero = short and heroShort or heroHeight
    self.hero:SetSize(width, hero)
    self.icon:ClearAllPoints()
    self.icon:SetPoint("BOTTOMLEFT", pad, short and 16 or 20)
    self.follow:ClearAllPoints()
    self.follow:SetPoint("BOTTOMRIGHT", -pad, short and 16 or 20)
    local left = pad + 56 + 16
    local room = math.max(
        60,
        width
            - left
            - pad
            - self.follow:GetWidth()
            - 16
            - (self.wish:IsShown() and self.wish:GetWidth() + 10 or 0)
    )
    Theme.font(self.name, "banner")
    if short or Theme.textWidth(self.name, 14) > room then
        Theme.font(self.name, "page")
    end
    local function low(region, y)
        region:ClearAllPoints()
        region:SetPoint("BOTTOMLEFT", left, y)
        region:SetWidth(room)
    end
    low(self.gain, short and 12 or 18)
    low(self.name, short and 30 or 37)
    low(self.kind, short and 56 or 72)
    local y = hero + 18
    local split = width >= twoColumns
    local side = split and math.max(270, math.floor(width * 0.34)) or width
    local main = split and width - side - columnGap or width
    self.stepsTitle:ClearAllPoints()
    self.stepsTitle:SetPoint("TOPLEFT", 0, -y)
    local bottom = self.steps:draw(self.data.steps, main, 0, y + 30)
    local x, at = split and main + columnGap or 0, split and y or bottom + 20
    self.getTitle:ClearAllPoints()
    self.getTitle:SetPoint("TOPLEFT", x, -at)
    at = at + 32
    if #self.changes == 0 then
        self.statsHint:ClearAllPoints()
        self.statsHint:SetPoint("TOPLEFT", x, -at)
        self.statsHint:SetWidth(side)
        at = at + math.ceil(self.statsHint:GetStringHeight() or 16) + 6
    end
    for index = 1, #self.changes do
        local row = self.stats[index]
        row.name:ClearAllPoints()
        row.name:SetPoint("TOPLEFT", x, -at)
        row.value:ClearAllPoints()
        row.value:SetPoint("TOPRIGHT", content, "TOPLEFT", x + side, -at)
        row.rule:ClearAllPoints()
        row.rule:SetPoint("TOPLEFT", x, -(at + 21))
        row.rule:SetWidth(side)
        at = at + statHeight
    end
    if self.otherCount > 0 then
        at = at + 12
        self.otherTitle:ClearAllPoints()
        self.otherTitle:SetPoint("TOPLEFT", x, -at)
        at = at + 30
        for index = 1, self.otherCount do
            local row = self.others[index]
            row.name:ClearAllPoints()
            row.name:SetPoint("TOPLEFT", x, -at)
            row.name:SetWidth(side - 70)
            row.value:ClearAllPoints()
            row.value:SetPoint("TOPRIGHT", content, "TOPLEFT", x + side, -(at + 1))
            at = at + statHeight
        end
    end
    if self.brief:IsShown() then
        at = at + 14
        self.briefText:SetWidth(side - 28)
        self.brief:ClearAllPoints()
        self.brief:SetPoint("TOPLEFT", x, -at)
        self.brief:SetSize(side, 36 + math.ceil(self.briefText:GetStringHeight() or 48) + 14)
        at = at + self.brief:GetHeight()
    end
    Widgets.fitScroll(self.scroll, math.max(bottom, at) + 10)
end
