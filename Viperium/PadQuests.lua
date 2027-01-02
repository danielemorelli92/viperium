local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Mouse, Parts, Group = addon.RewardExperienceView, addon.PadParts, addon.QuestTourGroup
local display = Widgets.display
local words, ui = L.padQuests, Mouse.ui

-- Missioni with the joystick, in the four chapters of the page of the mouse
-- (RewardExperienceView.lua), turned by LB and RB: the round of a zone is a map
-- (PadTour.lua), the quests for a group and all of them are lists with their sheet.
-- What a quest allows and where it leads are of the page of the mouse.
local View = setmetatable({}, { __index = Mouse })
View.__index = View
addon.PadQuests = View

function View.new(core, frame, heading, _, openUpgrade)
    local pane = Parts.pane(frame, heading)
    local self = setmetatable({
        core = core,
        frame = frame,
        pane = pane,
        signed = true,
        chapter = "tour",
        listed = "all",
        openUpgrade = openUpgrade,
        requested = {},
    }, View)
    self.bar = Parts.chapters(pane, core.platform, function(chapter)
        self.asked = nil
        self:choose(chapter)
        self:refresh(true)
    end)
    self.tour = addon.PadTour.new(self, pane, heading)
    self.group = setmetatable({ view = self, core = core }, Group)
    self.space = setmetatable({ view = self, core = core }, addon.QuestTourSpace)
    self.space.confirm = addon.PageParts.confirm(pane)
    addon.PadForm.over(pane, self.space.confirm)
    pane:HookScript("OnHide", function()
        self.space.confirm:Hide()
    end)
    self.list = addon.PadList.new(core, pane, function(key)
        self.listed, self.asked = key, nil
        self:refresh(true)
    end)
    local function hidden(run)
        return Parts.hidden(pane, function()
            local entry = self.list.shown
            if entry and entry.quest then
                run(entry.quest)
            end
        end)
    end
    self.help = hidden(function(quest)
        self.openHelp(quest)
    end)
    self.compare = hidden(function(quest)
        self.openUpgrade(quest, addon.Activities.recommendedItem(quest))
    end)
    self.place = hidden(function(quest)
        ui.navigation().openMap(core.platform, quest.map)
    end)
    return self
end

-- A quest --------------------------------------------------------------------------

-- The name of a piece; the client is asked once for the one it does not know.
function View:itemName(id)
    local platform = self.core.platform
    local name = addon.NameCatalog.itemName(platform, id)
    if not name and not self.requested[id] then
        self.requested[id] = true
        platform:read(platform.api.C_Item and platform.api.C_Item.RequestLoadItemDataByID, id)
    end
    return name and display(name) or L.activityLootItemLoading
end

function View:itemInfoUpdated(id, available)
    if available and self.requested[id] then
        self.requested[id] = nil
        if self.pane:IsVisible() and self.chapter ~= "tour" then
            self:refresh(true)
        end
    end
end

local function rewardsOf(self, quest)
    local rows = {}
    for _, row in ipairs(addon.ActivityDetails.rewards(self.core.platform, quest, self.core.upgrades)) do
        local color = row.item and Theme.qualityColor(Theme.itemQuality(row.item)) or nil
        rows[#rows + 1] = {
            row.item or "check",
            row.item and self:itemName(row.item) or row.title or row.detail,
            (row.item or row.title) and row.detail or nil,
            color,
        }
    end
    return rows[1] and { { L.activityDetailRewards, rows } } or nil
end

-- Who gives it, asks for it or takes it back, and where.
local function placeOf(self, quest)
    local platform = self.core.platform
    local nav = ui.navigation()
    if not nav then
        return nil
    end
    local place, stage = nav.questPlace(platform, quest.id, quest)
    if not place then
        return nil, stage
    end
    local inside = place.inside
    local where = type(inside) == "string"
            and L.dungeonQuestInsideOf:format(display(addon.DungeonCatalogue.name(platform, inside)))
        or inside and L.dungeonQuestInside
        or stage and addon.NameCatalog.zoneName(platform, place.map)
    local person = place.npc and display(addon.GameNames.npc(place.npc))
    local hidden = person and addon.QuestLead.hidden(not stage and quest.id or nil, place.npc)
    return addon.joined(person, where and display(where), hidden), stage, place
end

--- Leads to a quest and leaves the screen to the game, also where no map opens; why it
--- cannot be done is said at the foot of the page, which then stays.
function View:track(quest)
    local done = Mouse.track(self, quest)
    if next(done) ~= nil then
        addon.WorldMap.makeRoom()
    end
    return done
end

-- «Portami qui» and the journal, when the client and the quest have them.
local function waysOf(self, quest, place)
    local platform = self.core.platform
    local journal, mapped = self:inJournal(quest), ui.canOpenMap(platform)
    local lead = (journal or mapped and place)
            and {
                L.experienceTrack,
                function()
                    self:track(quest)
                end,
            }
        or nil
    local open = journal
            and self:canOpenJournal()
            and function()
                self.selectedQuest = quest
                self:openQuest()
                self.selectedQuest = nil
            end
        or nil
    return lead, open, not journal and mapped and quest.map ~= nil
end

local function questSheet(self, quest, state, place, stage)
    local platform = self.core.platform
    local area = quest.area or quest.map and addon.NameCatalog.zoneName(platform, quest.map)
    return {
        title = display(quest.name),
        text = quest.dungeon and display(quest.dungeon.name) or area and display(area) or nil,
        subject = quest.map and { map = quest.map, icon = "quest" } or nil,
        facts = {
            { words.state, state },
            place and { L.experiencePlace[stage or "offer"], place } or nil,
        },
        parts = rewardsOf(self, quest),
    }
end

function View:questEntry(entry)
    local quest, state = entry.quest, words.lists[entry.evidence]
    local place, stage, known = placeOf(self, quest)
    local lead, open, mapped = waysOf(self, quest, known)
    return {
        quest = quest,
        mapped = mapped,
        name = entry.name,
        text = addon.joined(state, entry.meta),
        value = entry.xp,
        file = ui.signs[entry.evidence][1],
        primary = lead,
        verb = open and L.activityOpenQuest or nil,
        open = open,
        sheet = function()
            return questSheet(self, quest, state, place, stage)
        end,
    }
end

-- The chapters ------------------------------------------------------------------------

local function drawAll(self, snapshot, loading)
    local rows, _, message = self:questList(snapshot)
    if loading and not snapshot then
        rows, message = {}, L.activityReading
    end
    -- A quest somebody asked for and that no list has comes first, as it is.
    local asked = self.asked
    for _, row in ipairs(rows) do
        asked = asked and row.quest.id ~= asked.id and asked or nil
    end
    if asked and asked.name then
        rows, message = { ui.questEntries(self, { asked })[1], unpack(rows) }, nil
    end
    local counts, entries = { all = #rows }, {}
    for _, row in ipairs(rows) do
        counts[row.evidence] = (counts[row.evidence] or 0) + 1
    end
    if not counts[self.listed] then
        self.listed = "all"
    end
    local names = { { "all", words.lists.all, #rows } }
    for _, key in ipairs({ "turnIn", "active", "offer" }) do
        names[#names + 1] = counts[key] and { key, words.lists[key], counts[key] } or nil
    end
    for _, row in ipairs(rows) do
        if self.listed == "all" or row.evidence == self.listed then
            entries[#entries + 1] = {
                key = row.quest.id,
                make = function()
                    return self:questEntry(row)
                end,
            }
        end
    end
    self.list:set(names, self.listed, entries, message)
end

function View:groupEntry(mission)
    local platform, texts = self.core.platform, L.tours
    local quest = self.group:questOf(mission)
    local about = self.group.about(platform, mission)
    local finds = self.openHelp ~= nil and addon.pageAvailable("groups") and not mission.ready
    local function lead()
        self:track(quest)
    end
    return {
        quest = quest,
        name = display(mission.name),
        text = about,
        value = mission.xp and L.experienceXP:format(addon.grouped(mission.xp)) or nil,
        icon = mission.indoors and "dungeon" or "groups",
        primary = finds and {
            texts.find,
            function()
                self.openHelp(quest)
            end,
        } or { texts.lead, lead },
        verb = finds and texts.lead or nil,
        open = finds and lead or nil,
        sheet = function()
            local place, stage = placeOf(self, quest)
            return {
                title = display(mission.name),
                text = about,
                subject = mission.indoors and mission.dungeon and addon.Art.dungeonSubject(mission.dungeon)
                    or mission.zone and { map = mission.zone, icon = "quest" }
                    or nil,
                facts = {
                    { words.state, words.lists[mission.ready and "turnIn" or "active"] },
                    place and { L.experiencePlace[stage or "offer"], place } or nil,
                },
                parts = rewardsOf(self, quest),
            }
        end,
    }
end

local function drawGroup(self)
    local missions, entries = self.group:missions(), {}
    local result = self.core.activities.result
    for index, mission in ipairs(missions) do
        entries[index] = {
            key = mission.id,
            make = function()
                return self:groupEntry(mission)
            end,
        }
    end
    self.list:set(
        { { "group", words.group, #missions } },
        "group",
        entries,
        not entries[1] and (result and result.tours and L.tours.groupEmpty or L.activityReading) or nil
    )
end

-- What to leave to make room: X leads to the quest, A asks before abandoning it.
function View:spaceEntry(mission)
    local quest = self.group:questOf(mission)
    return {
        quest = quest,
        name = display(mission.name),
        text = self.space:about(mission),
        value = self.space.worth(mission),
        icon = "quest",
        primary = {
            L.tours.lead,
            function()
                self:track(quest)
            end,
        },
        verb = L.tours.abandon,
        open = function()
            self.space:ask(mission)
        end,
        sheet = function()
            -- The same experience in the sheet as in the row.
            local told = setmetatable({ xp = mission.xp }, { __index = quest })
            local place, stage = placeOf(self, quest)
            return {
                title = display(mission.name),
                text = self.space:about(mission),
                subject = mission.zone and { map = mission.zone, icon = "quest" } or nil,
                facts = {
                    place and { L.experiencePlace[stage or "offer"], place } or nil,
                },
                note = (self.space.ready or 0) > 0 and self.space:hint() or L.tours.space.protected,
                parts = rewardsOf(self, told),
            }
        end,
    }
end

local function drawSpace(self)
    local missions, entries = self.space:missions(), {}
    for index, mission in ipairs(missions or {}) do
        entries[index] = {
            key = mission.id,
            make = function()
                return self:spaceEntry(mission)
            end,
        }
    end
    self.list:set(
        { { "space", self.space:places() } },
        "space",
        entries,
        not entries[1] and (missions and L.tours.space.empty or L.activityReading) or nil
    )
end

--- The crumb of the zones to choose from: B leads back to the round.
function View:shellPath()
    if self.chapter == "tour" and self.tour.picking and self.tour:current() then
        return {
            {
                text = L.tours.chapters.tour,
                open = function()
                    self.tour:choose(true)
                end,
            },
            { text = L.tours.zones },
        }
    end
    return nil
end

function View:more()
    if self.chapter == "tour" then
        return self.tour:more()
    end
    local more, entry = {}, self.list.shown
    local quest = entry and entry.quest
    if not quest then
        return more
    end
    if
        self.chapter == "all"
        and self.openHelp
        and self:inJournal(quest)
        and not quest.ready
        and addon.pageAvailable("groups")
    then
        more[1] = { L.experienceGuildHelp, self.help, own = true }
    end
    if addon.pageAvailable("upgrades") and addon.Activities.recommendedItem(quest) then
        more[#more + 1] = { L.experienceCompare, self.compare, own = true }
    end
    if entry.mapped then
        more[#more + 1] = { L.activityOpenMap, self.place, own = true }
    end
    return more
end

-- A quest somebody asked for: its row is the one chosen.
local function seek(self)
    local wanted = self.exactRecommendation or self.selectedQuest
    self.exactRecommendation, self.selectedQuest = nil, nil
    if wanted and wanted.id then
        self.listed, self.asked = "all", wanted
        self.list:point(wanted.id)
    end
end

function View:refresh(force)
    local snapshot, loading = self.core.activities:snapshot()
    local fighting, tours = ui.inCombat(self.core.platform), self.core.tours
    if
        not force
        and self.snapshot == snapshot
        and self.loading == loading
        and self.drawnChapter == self.chapter
        and self.fighting == fighting
        and self.drawnTour == tours.version
    then
        return
    end
    self.snapshot, self.loading, self.drawnChapter = snapshot, loading, self.chapter
    self.fighting, self.drawnTour = fighting, tours.version
    local names = L.tours.chapters
    self.bar:set(
        { { "tour", names.tour }, { "group", names.group }, { "all", names.all }, { "space", names.space } },
        self.chapter
    )
    local onTour = self.chapter == "tour"
    self.tour.frame:SetShown(onTour)
    self.list.pane:SetShown(not onTour)
    if onTour then
        self.tour:draw()
    elseif self.chapter == "group" then
        drawGroup(self)
    elseif self.chapter == "space" then
        drawSpace(self)
    else
        seek(self)
        drawAll(self, snapshot, loading)
    end
    -- What is on show changed: the choice begins where its first step is.
    local told = onTour and (self.tour.picking and "zones" or self.tour.round and "round" or "none")
        or self.chapter
    if self.told ~= told then
        self.told = told
        if onTour then
            self.frame.begin = self.tour:begin() or self.frame.begin
        end
        if self.onTab then
            self.onTab()
        end
    end
end
