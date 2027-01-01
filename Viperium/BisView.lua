local _, addon = ...
local L, Theme = addon.L, addon.Theme
-- Migliora › Percorso BIS. Cosa fare is where to go now and what goes on
-- meanwhile (WishRoadView), Cosa mi manca the character sheet with the steps to
-- each piece (BisGearView), I miei «Lo voglio» the saved pieces (WishListView,
-- only while that list is shown: Wishes.enabled).
local View = {}
View.__index = View
addon.BisView = View

local tabsHeight = 32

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
    local items, listed = {}, addon.Wishes.enabled
    for index, key in ipairs({ "todo", "gear", listed and "wishes" or nil }) do
        items[index] = { key, L.bis.tabs[key] }
    end
    self.tabs:set(items)
    self:addBuilds()
    local ways = setmetatable({
        list = function()
            self:open("wishes")
        end,
        mode = function(mode)
            self.bis:choose(mode)
            self:road():dirty()
            self:refresh()
        end,
    }, { __index = go })
    self.pages = {
        todo = addon.WishRoadView.new(core, pane, tabsHeight, ways),
        gear = addon.BisGearView.new(core, pane, tabsHeight, ways),
        wishes = listed and addon.WishListView.new(core, pane, self.tabs, ways) or nil,
    }
    self:watch()
    self:open("todo")
    return self
end

-- Goes on reading while the page is open.
function View:watch()
    local alone = { self.core.character }
    self.pane:SetScript("OnUpdate", function()
        local now = self.core.platform:time() or 0
        if now >= (self.nextRead or 0) then
            self.nextRead = now + 0.1
            local changed = self.squads:advance(alone, now)
            -- The road of another build reads its own comparison, which goes on
            -- while the client loads the pieces.
            if changed or self:otherBuild() then
                self:refresh()
            end
        end
    end)
end

-- The build chosen here, nil for the one in play or for another character's.
function View:otherBuild()
    local other = self.other
    return other and other.owner == self.core.character and other.build or nil
end

-- The reading the page shows: of the build in play, or of the one chosen.
function View:road()
    return self:otherBuild() and self.other or self.bis
end

-- Shows the road of another build; nil goes back to the one in play. It is a
-- way to look at this page: nothing else follows it and nothing is saved.
function View:chooseBuild(build)
    if build == self:otherBuild() then
        return
    end
    self.other = build and addon.BisRoad.new(self.core, build) or nil
    if self.other then
        self.other.owner = self.core.character
    end
    self.drawn = nil
    self:refresh()
end

-- The name of the build in play, nil when it is not known.
function View:activeName()
    local known = self.squads:fit(self.core.character)
    local build = known.fit and known.fit.build or known.build
    return build and addon.PreRaid.buildName(build)
end

-- The menu of the builds, at the right of the tabs.
function View:addBuilds()
    local menu = addon.NamePicker.dropdown(self.pane, L.bis.chooseBuild, 240, 0, 0, function(_, list)
        local name = self:activeName()
        list:CreateRadio(name and L.bis.activeBuild:format(name) or L.bis.activeUnknown, function()
            return self:otherBuild() == nil
        end, function()
            self:chooseBuild(nil)
        end, "active")
        list:CreateTitle(L.upgradeChooseBuild)
        local member = self.core.roster.members[self.core.character]
        for _, build in ipairs(addon.BisRoad.builds(self.core)) do
            local icon = addon.Art.roleIcon(addon.UpgradeView.ui.modelRoles[build], member.classID)
            local caption = ("|T%s:16:16:0:0|t %s"):format(icon, addon.PreRaid.buildName(build))
            list:CreateRadio(caption, function(value)
                return self:otherBuild() == value
            end, function(value)
                self:chooseBuild(value)
            end, build)
        end
    end)
    menu:ClearAllPoints()
    menu:SetPoint("RIGHT", self.pane, "TOPRIGHT", -14, -tabsHeight / 2)
    Theme.hint(menu, L.bis.chooseBuild, { L.bis.buildHint })
    self.builds = menu
    self.pane:HookScript("OnSizeChanged", function()
        self:arrangeBuilds()
    end)
end

function View:arrangeBuilds()
    local room = (self.pane:GetWidth() or 0) - (self.tabs:GetWidth() or 0) - 14 - 14
    self.room = math.max(120, math.min(260, room))
    self.builds:SetWidth(self.room)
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

-- Opens the detail of the first card of Cosa fare.
function View:openFirst()
    self:open("todo")
    local road = self.pages.todo.road
    local first = road and (road.steps[1] or road.meanwhile[1])
    if first then
        self.pages.todo:showDetail(addon.BisDetail.key(first))
    end
end

--- Opens the page on a tab; without one the tab stays. "detail" is the one of
--- the first card.
function View:choose(tab)
    if tab == "detail" then
        return self:openFirst()
    end
    self:open(self.pages[tab] and tab or self.tab)
end

--- The list changed, here or from the game.
function View:wishesChanged()
    self.bis:dirty()
    self:road():dirty()
    if self.pane:IsVisible() then
        self:refresh()
    end
end

function View:refresh()
    if not self.core:verified() then
        return
    end
    local bis = self:road()
    local road, new = bis:read()
    if not new and self.drawn == road then
        return
    end
    self.drawn = road
    local name = road.build and addon.PreRaid.buildName(road.build)
    self.builds:SetShown(self.tab ~= "wishes")
    self:arrangeBuilds()
    addon.NamePicker.caption(
        self.builds,
        name and road.other and (self.room >= 230 and L.bis.otherBuild:format(name) or name)
            or name and road.level and L.bis.who:format(name, road.level)
            or name
            or L.bis.chooseBuild
    )
    self.pages[self.tab]:refresh(road, bis)
end
