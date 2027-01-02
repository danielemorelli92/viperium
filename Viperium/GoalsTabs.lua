local _, addon = ...
-- Gilda › Raid di gilda, from the second roster on: a low card for each, those of the
-- player first, with the next date and how the player stands in it.
local Theme, Widgets = addon.Theme, addon.Widgets
local colors, Page = Theme.colors, addon.RosterPage
local Tabs = {}
Tabs.__index = Tabs
addon.GoalsTabs = Tabs

local cardHeight, gap, narrowest = 62, 14, 230

function Tabs.new(parent, core, choose)
    return setmetatable({
        frame = CreateFrame("Frame", nil, parent),
        core = core,
        choose = choose,
        cards = {},
        count = 0,
    }, Tabs)
end

function Tabs:card(index)
    local card = self.cards[index]
    if card then
        return card
    end
    card = CreateFrame("Button", nil, self.frame)
    card:SetHeight(cardHeight)
    card.band = addon.PageParts.band(card, self.core, cardHeight, 0.5)
    card.band:SetAllPoints()
    local top = card.band.top
    card.name = Theme.textLine(top, "bar", colors.goldBright)
    card.name:SetPoint("TOPLEFT", 14, -10)
    card.name:SetPoint("RIGHT", -14, 0)
    card.date = Theme.textLine(top, "meta", colors.railText)
    card.date:SetPoint("BOTTOMLEFT", 14, 11)
    card.status = Theme.textLine(top, "meta", colors.successText)
    card.status:SetPoint("BOTTOMRIGHT", -14, 11)
    card.mark = Theme.rectangle(top, colors.goldTitle, "OVERLAY")
    card.mark:SetHeight(3)
    card.mark:SetPoint("BOTTOMLEFT", 2, 0)
    card.mark:SetPoint("BOTTOMRIGHT", -2, 0)
    card:SetScript("OnClick", function()
        self.choose(card.id)
    end)
    self.cards[index] = card
    return card
end

--- The picture of a roster: its raid, or the one of the dungeons at 60.
function Tabs.subject(roster)
    return addon.Art.dungeonSubject(roster.content == "dungeon" and "scholomance" or roster.content)
end

function Tabs:draw(shown, at)
    self.count = #shown.list > 1 and #shown.list or 0
    self.frame:SetShown(self.count > 0)
    for index = 1, math.max(self.count, #self.cards) do
        local entry = index <= self.count and shown.list[index] or nil
        local card = entry and self:card(index) or self.cards[index]
        card:SetShown(entry ~= nil)
        if entry then
            local roster = entry.roster
            if card.content ~= roster.content then
                card.content = roster.content
                card.band.art:set(Tabs.subject(roster))
            end
            card.id = roster.id
            Theme.setText(card.name, Widgets.display(roster.name))
            local date, status, set = Page.card(entry, shown.dates, at)
            Theme.setText(card.date, date)
            card.date:SetTextColor(unpack(set and colors.railText or colors.goldTitle))
            Theme.setText(card.status, status)
            local inside = entry.standing == "in"
            card.status:SetTextColor(
                unpack(
                    inside and colors.successText
                        or entry.standing == "out" and colors.secondary
                        or colors.goldTitle
                )
            )
            card.chosen = roster == shown.roster
            card.mark:SetShown(card.chosen)
            Theme.setOutline(card.band.edges, card.chosen and colors.goldTitle or colors.frame)
        end
    end
end

--- Lays the cards out in `room`, on more lines when they are many; the height.
function Tabs:arrange(room)
    if self.count == 0 then
        return 0
    end
    self.frame:SetWidth(room)
    local row = math.max(1, math.min(self.count, 3, math.floor((room + gap) / (narrowest + gap))))
    local size = math.floor((room - (row - 1) * gap) / row)
    for index = 1, self.count do
        local card, place = self.cards[index], index - 1
        card:SetWidth(size)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", place % row * (size + gap), -math.floor(place / row) * (cardHeight + 10))
    end
    local height = math.ceil(self.count / row) * (cardHeight + 10) - 10
    self.frame:SetHeight(height)
    return height
end
