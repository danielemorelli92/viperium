local _, addon = ...
local L, Widgets = addon.L, addon.Widgets
local Groups, View, Pad = addon.GroupsView, addon.PadGroups, addon.PadForm
local Model, Reader, Group = addon.SignalModel, addon.SignalReader, addon.GroupParts
local display = Widgets.display

-- The form of a new search with the joystick (PadForm.lua). The draft, what a
-- dungeon brings with it and how it is published are of GroupFormView.lua.

local retry = 3 -- seconds, when the client has no list of the dungeons yet

function View:buildForm()
    local form = CreateFrame("Frame", nil, self.pane)
    form:SetAllPoints()
    self.form = form
    self.dates.host = Pad.over(form)
    self.formPad = Pad.new(self.core, form, self.parent, self.heading)
    -- Not one of a page of the mouse: the same that DatePicker.lua writes.
    self.departure = self.dates:field(form, 0, 0, true)
    self.departure.frame:Hide()
    self.departure.changed = function()
        self:refresh()
    end
end

function View:begin(category, dungeon)
    Groups.begin(self, category, dungeon)
    if self.screen == "form" then
        -- On what is still to be chosen.
        self.formPad:begin(category == "dungeon" and self.input.activity and "role" or "choice")
    end
end

function View:pickQuests()
    if not self.questChoice then
        self.questChoice = addon.GroupQuestsView.new(Pad.over(self.form), self.core, function()
            self:refresh()
        end)
    end
    Groups.pickQuests(self)
end

local function change(self, key, value)
    self.input[key] = value
    self:refresh()
end

-- Every dungeon the client knows, first those of the level of the player. Read
-- again only when the level changes, or when the client was not ready.
function View:dungeonChoices(at)
    local level, known = self.service:level(), self.dungeonList
    if known and known.level == level and (known.found or at < known.at + retry) then
        return known.values
    end
    local all, values, rest = Reader.dungeons(self.core.platform, level, true), {}, {}
    for _, activity in ipairs(all or {}) do
        local low, high = activity.low, activity.high
        local name = display(activity.name)
        if low > 0 and high < 100 then
            name = L.calendarPlace:format(name, low, high)
        end
        local list = activity.recommended and values or rest
        list[#list + 1] = { activity.id, name, activity = activity }
    end
    if values[1] and rest[1] then
        table.insert(values, 1, { title = L.padGroupForm.suited })
        values[#values + 1] = { title = L.calendarAllDungeons }
    end
    for _, entry in ipairs(rest) do
        values[#values + 1] = entry
    end
    self.dungeonList = { level = level, found = values[1] ~= nil, at = at, values = values }
    return values
end

function View:dungeonRow(at)
    local input, values, shown = self.input, self:dungeonChoices(at), L.padForm.choose
    for _, entry in ipairs(values) do
        shown = entry[1] and entry[1] == input.activity and entry[2] or shown
    end
    return {
        key = "choice",
        name = L.padGroupForm.dungeon,
        value = shown,
        choices = Pad.list(values, function()
            return input.activity
        end, function(id)
            for _, entry in ipairs(values) do
                if entry[1] == id then
                    addon.DungeonDraftView.select(self, entry.activity)
                end
            end
            self:refresh()
        end),
        off = not values[1] and L.groupActivitiesUnavailable or nil,
    }
end

-- One role with left and right, more than one from the list.
function View:roleRow()
    local input, names, at = self.input, {}, 0
    for index, role in ipairs(Model.roles) do
        if Model.hasRole(input.roles, role.bit) then
            names[#names + 1], at = L.calendarRoles[role.name], index
        end
    end
    local function set(mask)
        input.roles = mask
        self.service:chooseRoles(mask)
        self:refresh()
    end
    return {
        key = "role",
        name = L.padGroupForm.role,
        value = names[1] and table.concat(names, ", ") or L.padForm.choose,
        turn = function(step)
            set(Model.roles[(at - 1 + step) % #Model.roles + 1].bit)
        end,
        choices = function(_, menu)
            for _, role in ipairs(Model.roles) do
                menu:CreateCheckbox(L.calendarRoles[role.name], function(bit)
                    return Model.hasRole(input.roles, bit)
                end, function(bit)
                    set(input.roles + (Model.hasRole(input.roles, bit) and -bit or bit))
                end, role.bit)
            end
        end,
        about = L.padGroupForm.roleAbout,
    }
end

function View:questRow(key, name, about, off)
    local input = self.input
    local first, count = input.questNames[input.quests[1]], #input.quests
    return {
        key = key,
        name = name,
        value = count > 1 and tostring(count)
            or first and display(first)
            or L.padForm[key == "choice" and "choose" or "none"],
        verb = L.gamepadPage.choose,
        press = function()
            self:pickQuests()
        end,
        about = about,
        off = off,
    }
end

function View:battlegroundRow()
    local input, level, values = self.input, self.service:level(), {}
    for _, activity in ipairs(Model.battlegrounds) do
        if Model.bracket(activity, level) then
            values[#values + 1] = { activity, L.signalPvpActivities[activity] }
        end
    end
    return {
        key = "choice",
        name = L.padGroupForm.battleground,
        value = input.activity and L.signalPvpActivities[input.activity] or L.padForm.choose,
        choices = Pad.list(values, function()
            return input.activity
        end, function(activity)
            self.message = nil
            change(self, "activity", activity)
        end),
        off = not values[1] and L.signalBattlegroundLocked:format(
            Model.battlegroundMinimum(Model.battlegrounds[1])
        ) or nil,
    }
end

function View:formRows(at)
    local input, category, words = self.input, self.draftCategory, L.padGroupForm
    local kinds = {}
    for index, kind in ipairs(Model.categories) do
        kinds[index] = { kind, L.signalKinds[kind] }
    end
    local rows = {
        {
            key = "kind",
            name = words.kind,
            value = L.signalKinds[category],
            choices = Pad.list(kinds, function()
                return category
            end, function(kind)
                -- Without `begin` of the page: the choice stays on this row.
                Groups.begin(self, kind)
            end),
            about = L.signalKindInfo[category],
        },
    }
    local function put(row)
        rows[#rows + 1] = row
    end
    if category == "dungeon" then
        put(self:dungeonRow(at))
        put(self:roleRow())
        put({ title = L.signalGoals })
        for _, goal in ipairs({ { "xp", L.signalXp }, { "loot", L.signalLoot } }) do
            put({
                key = goal[1],
                name = goal[2],
                value = input[goal[1]] == true,
                set = function(on)
                    change(self, goal[1], on)
                end,
            })
        end
        put(self:questRow("quests", words.quests, words.questsAbout, not input.activity and L.why.dungeon))
    elseif category == "help" then
        put(self:questRow("choice", words.quest))
    elseif category == "battleground" then
        put(self:battlegroundRow())
    end
    if category ~= "questing" then
        put({ title = words.leave })
        put({
            key = "leave",
            name = L.calendarFactWhen,
            value = input.planned and words.later or words.now,
            choices = Pad.list({ { false, words.now }, { true, words.later } }, function()
                return input.planned == true
            end, function(planned)
                change(self, "planned", planned)
            end),
            about = words.leaveAbout,
        })
        if input.planned then
            put(Pad.dayRow(self.departure, at, self.dates))
            put(Pad.hourRow(self.departure, function()
                self:refresh()
            end))
        end
    end
    return rows
end

-- What is missing before it can be published.
local function missing(category, input)
    if category == "dungeon" and not input.activity then
        return L.why.dungeon
    elseif category == "help" and not input.quests[1] then
        return L.signalChooseHelp
    elseif category == "battleground" and not input.activity then
        return L.signalChooseBattleground
    end
end

-- The search as the guild will see it, and who will be told.
function View:formSummary(row, title, at)
    local category, input = self.draftCategory, self.input
    local dungeon = category == "dungeon" and title ~= nil
    local count = title and category ~= "questing" and self.service:audience(row)
    local facts = { { L.padGroups.from, Group.author(self.core.roster.members[self.core.character], false) } }
    local start = input.planned and self.departure:value()
    facts[2] = {
        L.padGroupForm.leave,
        start and addon.CalendarWords.sentence(addon.CalendarWords.shortMoment(start, at))
            or L.padGroupForm.now,
    }
    if category == "questing" then
        facts[2] = nil
    end
    return {
        title = display(title or L.groupsNotChosen),
        text = category == "questing" and L.signalQuestingInfo
            or not count and L.groupsAudiencePick
            or count == 0 and L.groupsAudienceNone
            or count == 1 and L.groupsAudienceOne
            or L.groupsAudience:format(count),
        facts = facts,
        parts = dungeon and self.gives(self.service.needs:of(row, at)) or nil,
    }
end

function View:refreshForm()
    local at, category, input = self.core.platform:serverTime(), self.draftCategory, self.input
    local row, title = self:draftRow()
    local key = ("%s:%s:%s"):format(category, tostring(input.activity), tostring(input.quests[1]))
    if self.draftKey ~= key then
        -- The same table for the same draft, so that its picture is drawn once.
        self.draftKey, self.draftSubject = key, Group.subject(self.core, row)
    end
    self.formPad:draw({
        title = L.groupsNewSearch,
        text = L.padGroupForm.new,
        subject = self.draftSubject,
        rows = self:formRows(at),
        summary = self:formSummary(row, title, at),
        problem = self.message and L[self.message] or nil,
        gold = {
            L.signalPublish[category],
            function()
                self:publish()
            end,
            missing(category, input),
        },
    })
end
