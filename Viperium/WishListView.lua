local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, Parts = Theme.colors, addon.WishParts
-- Percorso BIS › I miei «Lo voglio»: every piece saved with "Lo voglio", by place or by
-- date. From here a piece begins to be followed, rests or leaves the list.
local View = {}
View.__index = View
addon.WishListView = View

local gap, heading = 12, 42

--- `anchor` is the row of the tabs: the counts and the order share it.
function View.new(core, parent, anchor, go)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetAllPoints()
    local self = setmetatable(
        { core = core, go = go, pane = pane, anchor = anchor, cards = {}, heads = {}, sort = "place" },
        View
    )
    self.sorts = Theme.segmentedBar(pane, anchor:GetHeight(), function(key)
        self.sort = key
        self.scroll:SetVerticalScroll(0)
        self:draw()
    end)
    self.sorts:set({ { "place", L.wish.sorts.place }, { "recent", L.wish.sorts.recent } })
    self.sorts:SetPoint("TOPRIGHT", -14, 0)
    self.count = Theme.textLine(pane, "body", colors.goldTitle)
    self.scroll = Widgets.scrollFrame(pane)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    self.notice = addon.PageParts.notice(pane, "diamond", anchor:GetHeight() + 14)
    self.scroll:HookScript("OnSizeChanged", function()
        if pane:IsVisible() then
            self:draw()
        end
    end)
    return self
end

function View:SetShown(shown)
    self.pane:SetShown(shown)
end

--- `bis` says where a piece comes from (BisRoad).
function View:refresh(_, bis)
    self.facts = function(id)
        return bis:facts(id)
    end
    self:draw()
end

-- { { title, step, rows } }: the dungeons with most pieces first, what is
-- outside of them last.
function View:groups(rows)
    if self.sort == "recent" then
        return { { title = L.wish.recentTitle, rows = rows } }
    end
    local list, byKey, rest = {}, {}, { title = L.wish.elsewhere, rows = {} }
    for _, row in ipairs(rows) do
        local fact = self.facts(row.id)
        local group = rest
        if fact.dungeon then
            group = byKey[fact.dungeon]
            if not group then
                group = { title = Parts.place(self.core, fact), rows = {} }
                byKey[fact.dungeon], list[#list + 1] = group, group
            end
        end
        group.rows[#group.rows + 1] = row
    end
    table.sort(list, function(a, b)
        if #a.rows ~= #b.rows then
            return #a.rows > #b.rows
        end
        return a.title < b.title
    end)
    if #rest.rows > 0 then
        list[#list + 1] = rest
    end
    return list
end

local function buildHead(self)
    local head = CreateFrame("Frame", nil, self.scroll.content)
    head:SetHeight(heading)
    head.title = Theme.blockTitle(head, "")
    head.title:SetPoint("LEFT", 0, 0)
    head.all = Theme.actionButton(head, "secondary", L.wish.guideAll, 150, function()
        self.go.followAll(head.ids)
    end, 28)
    head.all:SetPoint("RIGHT", 0, 0)
    head.rule = Theme.rectangle(head, colors.dividerStrong)
    head.rule:SetHeight(1)
    return head
end

function View:drawHead(head, group)
    Theme.setText(head.title, group.title)
    head.ids = {}
    for _, row in ipairs(group.rows) do
        if not row.followed then
            head.ids[#head.ids + 1] = row.id
        end
    end
    local all = self.sort == "place" and #group.rows > 1 and #head.ids > 0
    head.all:SetShown(all)
    head.rule:ClearAllPoints()
    head.rule:SetPoint("LEFT", head.title, "RIGHT", 14, 0)
    head.rule:SetPoint("RIGHT", head, "RIGHT", all and -164 or 0, 0)
end

function View:drawCard(card, row)
    local go, id = self.go, row.id
    card:set({
        id = id,
        text = Parts.source(self.core, self.facts(id)),
        followed = row.followed ~= nil,
        button = not row.followed and {
            L.wish.guide,
            function()
                go.follow(id)
            end,
        } or nil,
        onPause = function()
            go.pause(id)
        end,
        onDrop = function()
            go.drop(id)
        end,
    })
end

function View:draw()
    local width = self.scroll:GetWidth() or 0
    if not self.facts then
        return
    end
    local rows = self.core.wishes:list()
    local followed = #self.core.wishes:followed()
    local empty = #rows == 0
    self.notice:say(empty and L.wish.empty or nil, L.wish.emptyHint:format(Parts.key() or L.wish.emptyKey))
    self.sorts:SetShown(not empty)
    self.sorts:select(self.sort)
    self.scroll:SetShown(not empty)
    -- In a narrow window the order goes under the tabs.
    local room = (self.pane:GetWidth() or 0) - self.anchor:GetWidth() - self.sorts:GetWidth() - 14
    local tight = room < 40
    local bar = self.anchor:GetHeight()
    self.sorts:ClearAllPoints()
    self.sorts:SetPoint("TOPRIGHT", -14, tight and -bar - 10 or 0)
    self.count:ClearAllPoints()
    if tight then
        self.count:SetPoint("TOPLEFT", 0, -bar - 18)
    else
        self.count:SetPoint("LEFT", self.anchor, "RIGHT", 14, 0)
        self.count:SetWidth(math.max(1, room - 28))
        self.count:SetJustifyH("CENTER")
    end
    local text = L.wish.counts:format(#rows, followed)
    Theme.setText(self.count, empty and "" or text)
    if not tight and Theme.textWidth(self.count, 7) > room - 28 then
        Theme.setText(self.count, L.wish.countsShort:format(#rows))
    end
    self.scroll:SetPoint("TOPLEFT", 0, -bar - 10 - (tight and bar + 10 or 0))
    if width <= 0 or empty then
        return
    end
    local content = self.scroll.content
    content:SetWidth(width)
    local columns = width >= 900 and 3 or width >= 560 and 2 or 1
    local wide = math.floor((width - (columns - 1) * gap) / columns)
    local groups = self:groups(rows)
    Parts.pool(self.heads, #groups, function()
        return buildHead(self)
    end)
    Parts.pool(self.cards, #rows, function()
        return Parts.card(content, self.core, self.go.piece)
    end)
    local y, used = 0, 0
    for index, group in ipairs(groups) do
        local head = self.heads[index]
        head:ClearAllPoints()
        head:SetPoint("TOPLEFT", 0, -y)
        head:SetWidth(width)
        self:drawHead(head, group)
        y = y + heading
        for place, row in ipairs(group.rows) do
            used = used + 1
            local card = self.cards[used]
            local column = (place - 1) % columns
            card:ClearAllPoints()
            card:SetPoint(
                "TOPLEFT",
                column * (wide + gap),
                -y - math.floor((place - 1) / columns) * (Parts.cardHeight + gap)
            )
            card:SetWidth(wide)
            self:drawCard(card, row)
        end
        y = y + math.ceil(#group.rows / columns) * (Parts.cardHeight + gap) + 6
    end
    Widgets.fitScroll(self.scroll, y)
end
