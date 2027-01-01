local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Groups, Model, Group = addon.GroupsView, addon.SignalModel, addon.GroupParts
local Parts, display = addon.PadParts, Widgets.display

-- Compagni with the joystick: who looks for company on the left, what it is
-- about and what one finds there on the right. All the rest, from the form of a
-- new search to the page of one, is that of GroupsView.
local View = setmetatable({}, { __index = Groups })
View.__index = View
addon.PadGroups = View

-- What a group gives the player, a line for each.
local function gives(needs)
    local rows = {}
    for index, phrase in ipairs(needs and addon.GroupNeeds.phrases(needs, true) or {}) do
        rows[index] = { "check", phrase }
    end
    return rows[1] and { { L.groupsForYou, rows } } or nil
end

function View:suggestionEntry(entry)
    local function begin()
        self:begin("dungeon", entry.activity)
    end
    local name = display(entry.activity.name)
    return {
        key = "activity:" .. entry.activity.id,
        name = name,
        text = L.padGroups.nobody,
        icon = "dungeon",
        verb = L.groupsSuggestedFind,
        open = begin,
        sheet = function()
            return {
                title = name,
                text = L.padGroups.nobody,
                subject = addon.Art.dungeonSubject(entry.key) or { icon = "dungeon" },
                parts = gives(entry.needs),
            }
        end,
    }
end

function View:sheetOf(entry, at)
    local row, core, words = entry.row, self.core, L.padGroups
    local member = core.roster.members[row.owner]
    local facts, meta = {}, self:metaLine(row)
    local function add(name, value)
        if value and value ~= "" then
            facts[#facts + 1] = { name, value }
        end
    end
    add(words.from, Group.author(member, entry.own))
    add(words.state, (self:cardState(entry, at)))
    add(words.about, meta)
    add(words.why, not entry.own and self:refusal(row, entry.reason))
    return {
        title = display(self.service:label(row)),
        text = entry.own and Group.waiting(self.service, row, at) or L.signalKinds[Model.category(row)],
        subject = Group.subject(core, row),
        facts = facts,
        parts = not entry.own and gives(self.service.needs:of(row, at)) or nil,
    }
end

function View:searchEntry(entry, at)
    local row = entry.row
    local member, kind = self.core.roster.members[row.owner], Model.category(row)
    -- The first button of a row of the mouse is the one of X.
    local action = self:cardActions(entry)[1]
    local state = self:cardState(entry, at)
    return {
        key = entry.key,
        name = display(self.service:label(row)),
        text = (entry.own and L.groupsYou or Widgets.memberName(member)) .. " · " .. state,
        color = entry.own and Theme.colors.goldBright
            or L.signalShortWarning[entry.reason] and Theme.colors.secondary
            or nil,
        icon = Groups.ui.kindIcons[kind],
        open = function()
            self:select(entry.key)
        end,
        primary = action and not action[4] and { action[2], action[3] } or nil,
        sheet = function()
            return self:sheetOf(entry, at)
        end,
    }
end

function View:buildBoard()
    local board = CreateFrame("Frame", nil, self.pane)
    board:SetAllPoints()
    self.board = board
    self.list = addon.PadList.new(self.core, board, function(key)
        self.kind = key ~= "all" and key or nil
        self:refresh()
    end)
    self.create = Parts.hidden(board, function()
        self:begin(self.kind or "dungeon")
    end)
    self.write = Parts.hidden(board, function()
        local entry = self.list.shown and self.searches[self.list.shown.key]
        if entry then
            local member = self.core.roster.members[entry.row.owner]
            Group.whisper(self.core, member, nil, Group.about(self.core, entry.row))
        end
    end)
end

function View:refreshBoard(at)
    local counts, words = { all = 0 }, L.padGroups
    for _, entry in ipairs(self.service:board(at)) do
        local kind = Model.category(entry.row)
        counts.all, counts[kind] = counts.all + 1, (counts[kind] or 0) + 1
    end
    local names = { { "all", words.all, counts.all } }
    for _, kind in ipairs(Model.categories) do
        if counts[kind] or kind == "dungeon" or kind == self.kind then
            names[#names + 1] = { kind, words[kind], counts[kind] or 0 }
        end
    end
    local entries = {}
    self.searches = {}
    for _, entry in ipairs((self:boardEntries(at))) do
        if entry.activity then
            entries[#entries + 1] = self:suggestionEntry(entry)
        elseif entry.row then
            self.searches[entry.key] = entry
            entries[#entries + 1] = self:searchEntry(entry, at)
        end
    end
    -- Always a way to begin, the only thing there when nobody is looking.
    entries[#entries + 1] = {
        key = "new",
        name = L.signalNew,
        text = L.groupsEmptyHint,
        icon = "groups",
        verb = L.signalNew,
        open = function()
            self:begin(self.kind or "dungeon")
        end,
        sheet = function()
            return {
                title = L.signalNew,
                text = counts.all == 0 and L.signalEmpty or "",
                subject = { file = addon.Art.picture("GuildFire") },
                parts = { { L.groupsEmptyHint, {} } },
            }
        end,
    }
    self.list:set(names, self.kind or "all", entries)
end

--- What «Altro» offers over the board.
function View:more()
    if self.screen ~= "board" then
        return {}
    end
    local more = { { L.signalNew, self.create } }
    local entry = self.list.shown and self.searches and self.searches[self.list.shown.key]
    if entry and not entry.own and Group.canWhisper(self.core) then
        more[2] = { L.groupsWhisper, self.write }
    end
    return more
end

function View:refresh(quiet)
    Groups.refresh(self, quiet)
    -- The other screens are still those of the mouse.
    self.signed = self.screen == "board"
end

function View.new(core, frame, heading, go)
    local self = Groups.new(core, frame, heading, go, View)
    self.pane:SetPoint("BOTTOMRIGHT", -addon.GamepadStage.margin, 0)
    self.status:SetPoint("BOTTOMRIGHT", self.pane, "BOTTOM", -120, 4)
    self.status:SetPoint("BOTTOMLEFT", 0, 4)
    self.status:SetJustifyH("LEFT")
    return self
end
