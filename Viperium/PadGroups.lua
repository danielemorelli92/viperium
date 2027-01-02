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

-- What takes something back. X is the button of what helps, and here it would
-- be one press away from a search that waited an hour: these are in «Altro».
local undoes = { [L.signalWithdraw] = true, [L.signalInterestCancel] = true }

-- What a group gives the player, a line for each.
function View.gives(needs)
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
        extra = true,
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
                parts = View.gives(entry.needs),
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
        parts = not entry.own and View.gives(self.service.needs:of(row, at)) or nil,
    }
end

function View:searchEntry(entry, at)
    local row = entry.row
    local member, kind = self.core.roster.members[row.owner], Model.category(row)
    -- The first button of a row of the mouse is the one of X.
    local action = self:cardActions(entry)[1]
    action = action and not action[4] and { action[2], action[3] } or nil
    local undo = action and undoes[action[1]] and action or nil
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
        primary = not undo and action or nil,
        undo = undo,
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
    self.undo = Parts.hidden(board, function()
        local entry = self.list.shown
        if entry and entry.undo then
            entry.undo[2]()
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
        extra = true,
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

local signed = { board = true, details = true, form = true }

--- What «Altro» offers over the board.
function View:more()
    if self.screen ~= "board" then
        return self.screen == "details" and self:searchActions() or {}
    end
    local more, shown = { { L.signalNew, self.create } }, self.list.shown
    local entry = shown and self.searches and self.searches[shown.key]
    local written = shown and shown.primary and shown.primary[1] == L.groupsWhisper
    if entry and not entry.own and not written and Group.canWhisper(self.core) then
        more[#more + 1] = { L.groupsWhisper, self.write, own = true }
    end
    if shown and shown.undo then
        more[#more + 1] = { shown.undo[1], self.undo, own = true }
    end
    return more
end

function View:refresh(quiet)
    Groups.refresh(self, quiet)
    -- The other screens are still those of the mouse.
    if addon.GamepadStage.suit(self, signed[self.screen] == true) then
        Groups.refresh(self)
    end
    if self.onTab and self.told ~= self.screen then
        self.told = self.screen
        self.onTab()
    end
end

function View.new(core, frame, heading, go)
    local self = Groups.new(core, frame, heading, go, View)
    self.parent, self.heading = frame, heading
    self.pane:SetPoint("BOTTOMRIGHT", -addon.GamepadStage.margin, 0)
    self.status:SetPoint("BOTTOMRIGHT", self.pane, "BOTTOM", -120, 4)
    self.status:SetPoint("BOTTOMLEFT", 0, 4)
    self.status:SetJustifyH("LEFT")
    return self
end
