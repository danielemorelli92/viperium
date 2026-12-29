local _, addon = ...
-- The search over the loot of every dungeon: its field, the names that the client
-- has to load first and the line with the results.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Catalogue = addon.DungeonCatalogue
local View = addon.DungeonLootView

-- The names that the client had to load are read a batch per refresh, each at most
-- this many times.
local shortestSearch, namesPerRefresh, nameTries = 3, 100, 6

-- The search covers every dungeon, from the list of them.
function View:buildSearch()
    self.search = Theme.textField(self.picker.pane, 300, L.dungeonLootSearch, 80)
    self.search:SetHeight(34)
    if self.search.SetTextInsets then
        self.search:SetTextInsets(34, 8, 0, 0)
    end
    self.search.placeholder:ClearAllPoints()
    self.search.placeholder:SetPoint("LEFT", 34, 0)
    Theme.icon(self.search, "search", 16, colors.gold):SetPoint("LEFT", 10, 0)
    self.search:SetPoint("TOPRIGHT", 0, 0)
    self.search:HookScript("OnTextChanged", function(box)
        local query = addon.trim(box:GetText() or "")
        if query ~= self.query then
            self.query = query
            self:layoutPage()
            self:rebuild(true)
        end
    end)
    -- The search shows how many results it has instead of the filters.
    self.results = Theme.text(self.picker.pane, "bar", colors.goldTitle)
    self.results:SetPoint("TOPLEFT", 0, -7)
    self.results:SetPoint("RIGHT", self.search, "LEFT", -12, 0)
    self.results:SetWordWrap(false)
end

function View:searching()
    return self.picking == true and #addon.NameCatalog.key(self.query) >= shortestSearch
end

-- The first search asks the client for the name of every item, once: those it
-- does not know yet wait here for learnNames.
function View:startNames()
    if self.unread then
        return
    end
    self.unread, self.nextName, self.nameCount, self.namesRead = {}, 1, 0, 0
    local seen = {}
    for _, entry in ipairs(Catalogue.journal()) do
        for _, id in ipairs(Catalogue.lootGroups(entry.key).items) do
            if not seen[id] then
                seen[id], self.nameCount = true, self.nameCount + 1
                if self:itemName(id) then
                    self.namesRead = self.namesRead + 1
                else
                    self.unread[#self.unread + 1] = { id = id, tries = 0 }
                end
            end
        end
    end
end

-- Reads the next batch of the names that wait. True when one matches.
function View:learnNames()
    local queue = self.unread
    local query, found = addon.NameCatalog.key(self.query), false
    local api = self.core.platform.api.C_Item
    local last = math.min(#queue, self.nextName + namesPerRefresh - 1)
    for index = self.nextName, last do
        local row = queue[index]
        queue[index] = false
        if self:itemName(row.id) then
            self.namesRead = self.namesRead + 1
            found = found or self.nameKeys[row.id]:find(query, 1, true) ~= nil
        else
            row.tries = row.tries + 1
            if row.tries == 1 then
                self.core.platform:read(api and api.RequestLoadItemDataByID, row.id)
            end
            if row.tries < nameTries then
                queue[#queue + 1] = row
            end
        end
    end
    self.nextName = last + 1
    return found
end

function View:namesPending()
    return self.nextName <= #self.unread
end

function View:showResults()
    local text
    if self:namesPending() then
        text = L.dungeonLootSearching:format(math.floor(self.namesRead / self.nameCount * 100))
    else
        local query = Widgets.display(self.query)
        text = self.found == 1 and L.dungeonLootOneResult:format(query)
            or L.dungeonLootResults:format(self.found, query)
    end
    Theme.setText(self.results, text)
end
