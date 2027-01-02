local _, addon = ...
-- The page Gruppi. Here are the board, one table with what is searched, who
-- leads and what the group lacks and gives, and the change of screen;
-- GroupFormView adds the form of a new search, GroupDetailView the page of one.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Model, Parts = addon.SignalModel, addon.GroupParts
local View = {}
View.__index = View
addon.GroupsView = View

local colors = Theme.colors

local function label(parent, left, top, color, style)
    local text = Theme.text(parent, style or "body", color)
    text:SetPoint("TOPLEFT", left, top)
    return text
end

local compact = Theme.sizes.compactButton
local function action(parent, kind, text, width, onClick)
    return Theme.actionButton(parent, kind, text, width, onClick, compact)
end

local function fit(control, minimum)
    control:SetWidth(math.max(minimum or 72, math.ceil(Theme.textWidth(control.label, 7)) + 26))
end

-- What the files of the page share.
View.ui = {
    label = label,
    action = action,
    fit = fit,
    kindIcons = { questing = "quest", help = "help", dungeon = "dungeon", battleground = "tournaments" },
}

local rowHeight, maxSuggestions = 56, 3
local buttonWidth, wordWidth, trail = 104, 60, 186

-- Entries of the chosen kind, or all of them grouped in category order. The
-- player's own search leads, then the ones that matter to the player.
local function ordered(entries, kind, weight)
    local buckets, position = {}, {}
    for index, entry in ipairs(entries) do
        local category = Model.category(entry.row)
        buckets[category] = buckets[category] or {}
        table.insert(buckets[category], entry)
        position[entry] = index
    end
    local list = {}
    for _, category in ipairs(Model.categories) do
        local bucket = (not kind or kind == category) and buckets[category] or {}
        table.sort(bucket, function(a, b)
            local first, second = weight(a), weight(b)
            if first ~= second then
                return first > second
            end
            return position[a] < position[b]
        end)
        for _, entry in ipairs(bucket) do
            list[#list + 1] = entry
        end
    end
    return list
end

-- Fills the buttons of a row, from the right, with { kind, caption, run,
-- reason } specs; the reason says why the button is off.
local function setActions(row, specs)
    local right = 0
    for index = #row.actions, 1, -1 do
        local button, spec = row.actions[index], specs[index]
        button:SetShown(spec ~= nil)
        if spec then
            Theme.styleButton(button, spec[1])
            Theme.setText(button.label, spec[2])
            button:SetText(spec[2])
            local least = spec[1] == "plain" and wordWidth or buttonWidth
            button:SetWidth(math.max(least, math.ceil(Theme.textWidth(button.label, 7)) + 20))
            button.run = spec[3]
            Theme.allow(button, not spec[4], spec[4])
            button:ClearAllPoints()
            button:SetPoint("RIGHT", -right, 0)
            right = right + button:GetWidth() + 8
        end
    end
end

--- `class` is the view that goes on from this one (PadGroups.lua).
function View.new(core, frame, heading, go, class)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local fields = {
        core = core,
        service = core.groups,
        pane = pane,
        frame = frame,
        screen = "board",
        go = go,
    }
    local self = setmetatable(fields, class or View)
    self.status = label(pane, 0, 0, colors.gold)
    self.status:ClearAllPoints()
    self.status:SetPoint("BOTTOMRIGHT", 0, 6)
    self.status:SetPoint("BOTTOMLEFT", 150, 6)
    self.status:SetJustifyH("RIGHT")
    self.dates = addon.DatePicker.new(pane, core.platform)
    self:buildBoard()
    return self
end

addon.PageParts.lazy(View, { form = "buildForm", details = "buildDetails", outside = "buildOutside" })

function View:buildOutside()
    self.outside = addon.OutsideView.new(self)
end

-- The kind filter: one joined strip, each segment flagged when selected.
local function kindChoices(parent, onSelect)
    local keys, captions = { "all" }, { L.signalAll }
    for _, kind in ipairs(Model.categories) do
        keys[#keys + 1], captions[#captions + 1] = kind, L.signalKinds[kind]
    end
    local group = Theme.choices(parent, captions, function(index)
        onSelect(keys[index])
    end, true, compact)
    group.keys, group.views = keys, true
    return group
end

local function selectKind(group, kind)
    local selected
    for index, key in ipairs(group.keys) do
        group.buttons[index].selected = key == kind
        if key == kind then
            selected = index
        end
    end
    Theme.selectChoice(group, selected)
end

function View:buildBoard()
    local pane = CreateFrame("Frame", nil, self.pane)
    pane:SetAllPoints()
    self.board = pane
    self.filters = kindChoices(pane, function(kind)
        self.kind = kind ~= "all" and kind or nil
        self:refresh()
    end)
    self.create = action(pane, "primary", L.signalNew, 150, function()
        self:begin(self.kind or "dungeon")
    end)
    fit(self.create, 130)
    self.create:SetPoint("TOPRIGHT", 0, 0)
    self.grid = CreateFrame("Frame", nil, pane)
    self.grid:SetPoint("BOTTOMRIGHT", 0, 0)
    -- The filters share the first line with the button when they fit, and
    -- take their own line below it otherwise.
    local function arrange(_, width)
        width = width or 0
        if width <= 0 then
            return
        end
        local room = width - self.create:GetWidth() - 14
        self.filters:ClearAllPoints()
        for _, button in ipairs(self.filters.buttons) do
            Theme.buttonFont(button, width < 620 and "meta" or "body")
        end
        Theme.layoutChoices(self.filters, nil)
        local top
        if self.filters:GetWidth() <= room then
            self.filters:SetPoint("TOPLEFT", 0, 0)
            top = compact + Theme.sizes.gap
        else
            Theme.layoutChoices(self.filters, width)
            self.filters:SetPoint("TOPLEFT", 0, -compact - 8)
            top = 2 * compact + 8 + Theme.sizes.gap
        end
        self.grid:SetPoint("TOPLEFT", 0, -top)
    end
    pane:HookScript("OnSizeChanged", arrange)
    arrange(pane, pane:GetWidth())
    self.table = addon.ListTable.new(self.grid, {
        columns = {
            { key = "where", caption = L.groupsColumns.where, share = 36, meta = true },
            { key = "leader", caption = L.groupsColumns.leader, share = 16, from = 640, meta = true },
            { key = "state", caption = L.groupsColumns.state, share = 40, meta = true },
        },
        rowHeight = rowHeight,
        trail = trail,
        build = function(row)
            row.actions = {}
            for index = 1, 2 do
                row.actions[index] = action(row, "secondary", "", buttonWidth, function(control)
                    if control.run then
                        control.run()
                    end
                end)
            end
            Theme.hint(row, function(control)
                return control.tooltip
            end)
        end,
        draw = function(row, entry)
            self:drawRow(row, entry)
        end,
        onClick = function(entry)
            if entry.activity then
                self:begin("dungeon", entry.activity)
            else
                self:select(entry.key)
            end
        end,
    })
    self.table.frame:SetAllPoints()
    -- Nobody looking: say so with the way to start.
    self.notice = addon.PageParts.notice(self.grid, "groups", 0)
end

--- The tabs of the shell: who can be helped, and the board with its forms.
function View:shellTab()
    return self.screen == "help" and "help" or nil
end

function View:openShellTab(screen)
    self.screen, self.key, self.message = screen or "board", nil, nil
    self:refresh()
end

function View:open(kind)
    if kind then
        self.kind = kind
    end
    self.screen, self.page, self.key, self.message = "board", 1, nil, nil
    self.service:touch()
    self:refresh()
end

-- The player's own dungeon search already started has a page of its own, with
-- the search outside the guild.
function View:ownSearch(key)
    local at = self.core.platform:serverTime()
    return at and self.service:ready() and self.core.outside:own(key, at) ~= nil
end

function View:select(key)
    if self:ownSearch(key) then
        self:need("outside")
        self.outside.publishing, self.outside.messages = nil, nil
        self.screen, self.key, self.message = "outside", key, nil
        self:refresh()
        return
    end
    self:need("details")
    self.screen, self.key, self.message = "details", key, nil
    self.scroll:SetVerticalScroll(0)
    self:refresh()
end

function View:warning(entry)
    local reason, row = entry.reason, entry.row
    if not reason then
        return
    end
    local message = L[reason]
    if reason == "signalPvpMismatch" then
        local alts = self.service:altNames(row)
        if #alts > 0 then
            message = message .. "\n" .. L.signalAltMatches:format(Widgets.display(table.concat(alts, ", ")))
        end
    end
    return message
end

local function questCount(count)
    return count == 1 and L.groupsQuestOne or L.groupsQuestCount:format(count)
end

--- Why this player cannot join a search, in a sentence; nothing when they can.
function View:refusal(row, reason)
    local level = self.service:level()
    if Model.fitsLevel(row, level) then
        return
    elseif not level then
        return L.why.levelUnknown
    elseif row.kind == "pvp" then
        return self:warning({ row = row, reason = reason }) or L.signalPvpMismatch
    end
    return L.why.level:format(L.calendarLevelFrom:format(row.minimum), level)
end

-- The one meta line of a card: level range or bracket, quests, goals.
function View.metaLine(_, row)
    local parts = {}
    if row.kind == "questing" then
        parts[1] = questCount(#row.quests)
    elseif row.kind == "help" then
        parts[1] = row.minimum > 0 and L.groupsFromLevel:format(row.minimum) or nil
    elseif row.kind == "pvp" then
        parts[1] = L.signalBracketDetail:format(row.low, row.high)
    else
        parts[1] = row.low > 0 and row.high < 100 and L.signalLevelRange:format(row.low, row.high) or nil
        if row.xp then
            parts[#parts + 1] = L.signalXp
        end
        if row.loot then
            parts[#parts + 1] = L.signalLoot
        end
        if #row.quests > 0 then
            parts[#parts + 1] = questCount(#row.quests)
        end
    end
    return table.concat(parts, " · ")
end

-- The card's state: the places still free, who wants to join, or timing.
function View:cardState(entry, at)
    local row = entry.row
    if row.start > at then
        return self.service:timing(row, at), colors.goldTitle
    elseif row.copy or not Model.joinable(row) then
        return self.service:timing(row, at), colors.successText
    end
    local people = self.service:people(entry.key)
    if row.kind == "dungeon" and (row.roles > 0 or #people > 1) then
        local _, _, free = Model.seat(people)
        return Parts.missing(free), colors.successText
    end
    return Parts.interested(#people - 1), colors.successText
end

function View:cardActions(entry)
    local row, key = entry.row, entry.key
    if entry.own then
        return {
            {
                "red",
                L.signalWithdraw,
                function()
                    local status, listing = self.core.outside:stop(key)
                    self.message = listing or status
                    self:refresh()
                end,
            },
        }
    end
    local specs = {}
    local refusal = self:refusal(row, entry.reason)
    if Model.joinable(row) and not row.copy then
        local _, interested = self.service:interestRoster(key)
        specs[1] = {
            entry == self.best and not interested and "primary" or "secondary",
            interested and L.signalInterestCancel or L.signalInterested,
            function()
                self.message = self.service:setInterest(key, not interested)
                self:refresh()
            end,
            not interested and refusal or nil,
        }
    end
    local member = self.core.roster.members[row.owner]
    local util = self.core.platform.api.ChatFrameUtil
    if member and member.target and util and type(util.SendTell) == "function" then
        specs[#specs + 1] = {
            #specs == 0 and "secondary" or "plain",
            L.groupsWhisper,
            function()
                addon.GameWindows.whisper(self.core.platform, member.target, nil, Parts.about(self.core, row))
            end,
            refusal,
        }
    end
    return specs
end

function View:drawRow(control, entry)
    control.tooltip = nil
    local row, at = entry.row, self.drawnAt
    if entry.heading then
        setActions(control, {})
        return
    elseif entry.activity then
        -- A dungeon worth going to that nobody is looking for yet.
        control:put("where", Widgets.display(entry.activity.name), colors.text, Parts.needsLine(entry.needs))
        control:put("leader", "")
        control:put("state", "")
        control.metas.where:SetTextColor(unpack(colors.successText))
        control.metas.where:SetWidth(self.table.width - trail)
        setActions(control, {
            {
                "secondary",
                L.groupsSuggestedFind,
                function()
                    self:begin("dungeon", entry.activity)
                end,
            },
        })
        return
    end
    local member = self.core.roster.members[row.owner]
    local warning = L.signalShortWarning[entry.reason]
    local kind = entry.own and L.signalOwn or L.signalKinds[Model.category(row)]
    local meta = self:metaLine(row)
    control:put(
        "where",
        Widgets.display(self.service:label(row)),
        warning and colors.muted or colors.text,
        meta ~= "" and kind .. " · " .. meta or kind
    )
    -- Where the line is short the name says already that it is a dungeon.
    local second = control.metas.where
    if
        row.kind == "dungeon"
        and not entry.own
        and meta ~= ""
        and Theme.textWidth(second) > second:GetWidth()
    then
        Theme.fitText(second, meta, second.style)
    end
    control.metas.where:SetTextColor(unpack(entry.own and colors.goldTitle or colors.muted))
    control:put(
        "leader",
        entry.own and L.groupsYou or Widgets.memberName(member),
        member and Theme.classColor(member.classID) or colors.text,
        row.copy and L.signalCopy
            or member and member.className and member.level and L.membersClassLevel:format(
                Widgets.display(member.className),
                member.level
            )
            or ""
    )
    -- The second line decides: what stops the player, or what the group gives.
    local gives = not warning and not entry.own and Parts.needsLine(self.service.needs:of(row, at))
    if row.kind == "questing" and not entry.own and entry.reason then
        gives = L[entry.reason]
    elseif entry.own then
        gives = Parts.waiting(self.service, row, at)
    end
    local state, stateColor = self:cardState(entry, at)
    control:put("state", state, warning and colors.muted or stateColor, warning or gives or "")
    control.metas.state:SetTextColor(
        unpack(
            warning and colors.goldTitle
                or entry.own and colors.muted
                or gives and colors.successText
                or colors.muted
        )
    )
    control.tooltip = self:warning(entry)
    setActions(control, self:cardActions(entry))
end

--- Dungeons with something for the player that nobody is searching yet.
function View:suggested(at)
    local result = self.core.activities and self.core.activities:snapshot()
    local searching, rows = {}, {}
    for _, entry in ipairs(self.service:board(at)) do
        if entry.row.kind == "dungeon" then
            searching[entry.row.activity] = true
        end
    end
    for _, row in ipairs(result and result.dungeons or {}) do
        local needs = not searching[row.id] and self.service.needs:dungeon(row.activity, at)
        if needs and needs.strong and #rows < maxSuggestions then
            rows[#rows + 1] = { activity = row.activity, needs = needs, key = row.dungeonKey }
        end
    end
    return rows
end

-- The search that gives this player most, the only one with a gold button: a
-- dungeon with something they need, then any other they can join.
function View:bestOf(entries, at)
    local best, most
    for _, entry in ipairs(entries) do
        local row = entry.row
        local open = row and not entry.own and not row.copy and Model.joinable(row)
        if open and not L.signalShortWarning[entry.reason] and not self:refusal(row, entry.reason) then
            local weight = (self.service.needs:of(row, at).strong and 2 or 0)
                + (row.kind == "dungeon" and 1 or 0)
            if not best or weight > most then
                best, most = entry, weight
            end
        end
    end
    return best
end

--- What the board shows of the kind chosen, the best for the player in self.best;
--- how many are searches, before the dungeons nobody is looking for yet.
function View:boardEntries(at)
    local weights = {}
    local entries = ordered(self.service:board(at), self.kind, function(entry)
        if not weights[entry] then
            weights[entry] = entry.own and 3
                or not entry.dashboard and 0
                or self.service.needs:of(entry.row, at).strong and 2
                or 1
        end
        return weights[entry]
    end)
    self.drawnAt, self.best = at, self:bestOf(entries, at)
    local searches = #entries
    if not self.kind or self.kind == "dungeon" then
        for index, row in ipairs(self:suggested(at)) do
            if index == 1 then
                entries[#entries + 1] = { heading = L.groupsSuggested }
            end
            entries[#entries + 1] = row
        end
    end
    return entries, searches
end

function View:refreshBoard(at)
    local entries, searches = self:boardEntries(at)
    selectKind(self.filters, self.kind or "all")
    Theme.styleButton(self.create, self.best and "secondary" or "primary")
    self.notice:say(#entries == 0 and L.signalEmpty or nil, L.groupsEmptyHint)
    -- With suggestions alone their title says that nobody is looking.
    if searches == 0 and entries[1] then
        entries[1].heading = L.groupsNobodySuggested
    end
    self.table:set(entries)
end

--- `quiet` marks the refresh of every half second: the form changes while the
--- player types, the outside search looks at its own changes, the rest changes
--- with the time.
function View:refresh(quiet)
    local at = self.core.platform:serverTime()
    local ready = at and self.service:ready()
    local timed = self.screen ~= "form" and self.screen ~= "outside"
    if addon.PageParts.settled(self, ready and at, quiet and timed) then
        return
    end
    local record
    if ready and (self.screen == "details" or self.screen == "outside") then
        record = self.service:get(self.key)
        if not record then
            self.screen, self.key = "board", nil
        end
    end
    local help = self.screen == "help"
    if help and not self.help then
        local pages = setmetatable({
            request = function(key)
                self:select(key)
            end,
        }, { __index = self.go })
        self.help = addon.HelpView.new(self.core, self.pane, pages)
    end
    if self.help and (help and ready) then
        self.help:show()
    elseif self.help then
        self.help:hide()
    end
    if self.onTab and self.wasHelp ~= help then
        self.wasHelp = help
        self.onTab()
    end
    self.board:SetShown(ready and self.screen == "board" or false)
    self:showBuilt(ready and self.screen or nil)
    -- The choice of the quests lies over the whole page: only over its form.
    if self.questChoice and not (ready and self.screen == "form") then
        self.questChoice:close()
    end
    if ready and self.screen == "form" then
        self:refreshForm()
    elseif ready and self.screen == "details" then
        self:refreshDetails(record, at)
    elseif ready and self.screen == "outside" then
        self.outside:refresh(self.key, record, at, quiet)
    elseif ready and not help then
        self:refreshBoard(at)
    end
    local message = not ready and L.signalUnavailable or (self.message and L[self.message] or "")
    local form = ready and self.screen == "form"
    -- The page of the own search has its own line for what happened.
    local own = ready and self.screen == "outside"
    if own and self.message then
        self.outside.message, self.outside.messageUntil = self.message, self.core.outside:now() + 6
        self.message = nil
        self.outside:refresh(self.key, record, at)
    end
    Theme.setText(self.status, (form or own) and "" or message)
    if self.formStatus then
        Theme.setText(self.formStatus, form and message or "")
    end
end
