local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors, Parts = Theme.colors, addon.WishParts
-- Migliora › Percorso BIS. Cosa fare is where to go now and what goes on
-- meanwhile (WishRoadView), Cosa mi manca the character sheet with the steps to
-- each piece (BisGearView), I miei «Lo voglio» the saved pieces (WishListView).
local View = {}
View.__index = View
addon.BisView = View

local tabsHeight = 32
local tabs = { "todo", "gear", "wishes" }

--- go = the ways the pieces lead out of the page, by name (UI).
function View.new(core, frame, heading, go)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local self = setmetatable({ core = core, pane = pane }, View)
    self.bis, self.squads = addon.BisRoad.of(core), addon.Squads.of(core)
    self.tabs = Theme.segmentedBar(pane, tabsHeight, function(tab)
        self:open(tab)
    end)
    self.tabs:SetPoint("TOPLEFT")
    local items = {}
    for index, key in ipairs(tabs) do
        items[index] = { key, L.bis.tabs[key] }
    end
    self.tabs:set(items)
    self.who = Parts.line(pane, "body", colors.goldTitle)
    self.who:SetJustifyH("RIGHT")
    self.who:SetPoint("LEFT", self.tabs, "RIGHT", 14, 0)
    self.who:SetPoint("RIGHT", pane, "TOPRIGHT", -14, -tabsHeight / 2)
    local ways = setmetatable({
        list = function()
            self:open("wishes")
        end,
        mode = function(mode)
            self.bis:choose(mode)
            self:refresh()
        end,
    }, { __index = go })
    self.pages = {
        todo = addon.WishRoadView.new(core, pane, tabsHeight, ways),
        gear = addon.BisGearView.new(core, pane, tabsHeight, ways),
        wishes = addon.WishListView.new(core, pane, self.tabs, ways),
    }
    local alone = { core.character }
    pane:SetScript("OnUpdate", function()
        local now = core.platform:time() or 0
        if now >= (self.nextRead or 0) then
            self.nextRead = now + 0.1
            if self.squads:advance(alone, now) then
                self:refresh()
            end
        end
    end)
    self:open("todo")
    return self
end

--- Shows one of the tabs: "todo", "gear" or "wishes".
function View:open(tab)
    self.tab, self.drawn = tab, nil
    for key, page in pairs(self.pages) do
        page:SetShown(tab == key)
    end
    self.tabs:select(tab)
    self:refresh()
end

--- Opens the page on a tab; without one the tab stays.
function View:choose(tab)
    self:open(L.bis.tabs[tab] and tab or self.tab)
end

--- The list changed, here or from the game.
function View:wishesChanged()
    self.bis:dirty()
    if self.pane:IsVisible() then
        self:refresh()
    end
end

function View:refresh()
    if not self.core:verified() then
        return
    end
    local road, new = self.bis:read()
    if not new and self.drawn == road then
        return
    end
    self.drawn = road
    local name = road.build and addon.PreRaid.buildName(road.build)
    self.who:SetShown(self.tab ~= "wishes")
    Theme.setText(self.who, name and road.level and L.bis.who:format(name, road.level) or name or "")
    self.pages[self.tab]:refresh(road, self.bis)
end
