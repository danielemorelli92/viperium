local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
local View = addon.RewardExperienceView
local ui = View.ui
local navigation, inCombat, canOpenMap = ui.navigation, ui.inCombat, ui.canOpenMap
local questState, evidenceStyles = ui.questState, ui.evidenceStyles

-- The open quest of the page Missioni, on the right half: its facts, rewards
-- and actions, and what "Traccia" does with a quest or with the next one.

-- The first quest of the zone on show, else the first of the next steps.
function View:nextStop(snapshot)
    local rows = snapshot and snapshot.quests
    if self.zoneMode then
        return self.firstQuest
    end
    return rows and rows[1] or nil
end

-- Tracks a quest: the journal quest goes to the objective tracker, an offer
-- opens the map on its zone (a waypoint only at verified coordinates).
function View:track(row)
    local nav = navigation()
    if not row or not nav then
        return {}
    end
    local name = addon.Widgets.display(row.name)
    if inCombat(self.core.platform) then
        addon.Widgets.printLine(L.experienceTrackCombat)
        return {}
    end
    -- An offer may have been taken since the list was read.
    local place, stage = nav.questPlace(self.core.platform, row.id, row)
    local inside = place and place.inside
    if inside and inside == addon.DungeonLootModel.current(self.core.platform) then
        addon.Widgets.printLine(
            L.experienceInsideAlready:format(
                addon.Widgets.display(addon.DungeonCatalogue.name(self.core.platform, inside))
            )
        )
        return {}
    end
    local label, detail = addon.QuestLead.words(self.core.platform, row.id, stage, place, row.name)
    local entered = nav.enter(place, label)
    local target = not entered and place or {}
    local done = nav.track(self.core, {
        quest = (stage or not row.source) and row.id or nil,
        map = target.map,
        x = target.x,
        y = target.y,
        label = label or target.npc or name,
        detail = detail,
    })
    done.map = done.map or entered or nil
    local followed = done.watched or done.waypoint or done.map
    addon.Widgets.printLine((followed and L.experienceTrackDone or L.experienceTrackFailed):format(name))
    if stage and not place then
        nav.explainQuest(self.core.platform, row.id)
    end
    self:refresh(true)
    return done
end

function View:trackNextStop()
    local snapshot = self.core.activities:snapshot()
    local row = self:nextStop(snapshot)
    if not row then
        local zone = self.shownZone
        if zone then
            navigation().openMap(self.core.platform, zone)
        end
        return
    end
    if not self.zoneMode then
        self.mode, self.selected = "quests", nil
    end
    self.exactRecommendation, self.selectedQuest = nil, row
    local done = self:track(row)
    -- The map shows where to go, also when the quest was already tracked.
    if
        done.watched
        and not done.map
        and not navigation().openQuest(self.core.platform, row.id)
        and row.map
    then
        navigation().openMap(self.core.platform, row.map)
    end
end

-- The quest column: state, place and source facts, the rewards and the
-- actions (Traccia, journal or map, help from the guild, comparison).
function View:makeQuestPanel()
    local sizes = Theme.sizes
    local panel = Theme.panel(self.pane, "")
    self.close = Theme.link(panel.header, L.experienceClose, function()
        self.selectedQuest, self.exactRecommendation = nil, nil
        self:refresh(true, true)
    end)
    self.close:SetPoint("RIGHT")
    panel.title:SetPoint("RIGHT", self.close, "LEFT", -10, 0)
    panel.title:SetWordWrap(false)
    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 1, -sizes.panelHeader - 8)
    scroll:SetPoint("BOTTOMRIGHT", -24, 2 * sizes.compactButton + 8 + 2 * sizes.panelPadding)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    self.facts = {}
    for index, key in ipairs({ "state", "zone", "place" }) do
        local fact = CreateFrame("Frame", nil, content)
        fact:SetHeight(24)
        fact.label = Theme.text(fact, "meta", colors.muted)
        fact.label:SetPoint("LEFT", sizes.panelPadding - 1, 0)
        fact.label:SetText(L.experienceFacts[key])
        fact.value = Theme.text(fact, "meta", colors.text)
        fact.value:SetPoint("RIGHT", -4, 0)
        fact.value:SetJustifyH("RIGHT")
        fact.value:SetWordWrap(false)
        if key ~= "place" then
            fact.value:SetPoint("LEFT", fact.label, "RIGHT", 8, 0)
        end
        if key == "state" then
            fact.chip = Theme.chip(fact, "grey", "")
            fact.chip:SetPoint("RIGHT", -4, 0)
        end
        if key == "place" then
            -- The gate says that the place is inside a dungeon.
            fact.gate = Theme.icon(fact, "dungeon", 20)
            fact.gate:SetPoint("RIGHT", fact.value, "LEFT", -6, 0)
        end
        fact.index, fact.key = index, key
        self.facts[key] = fact
    end
    self.factsRule = Theme.rectangle(content, colors.divider, "ARTWORK")
    self.factsRule:SetHeight(1)
    local host = CreateFrame("Frame", nil, content)
    host:SetSize(1, 1)
    self.detailsHost = host
    self:ensureDetails()
    scroll:HookScript("OnSizeChanged", function(_, width)
        self:arrangeQuest(width)
    end)
    local function button(kind, caption, action)
        return Theme.actionButton(panel, kind, caption, 110, action, sizes.compactButton)
    end
    self.trackQuest = button("primary", L.experienceTrack, function()
        self:track(self.selectedQuest)
    end)
    self.journal = button("secondary", L.activityOpenQuest, function()
        self:openQuest()
    end)
    self.help = button("secondary", L.experienceGuildHelp, function()
        local row = self.selectedQuest
        if row and self.openHelp then
            self.openHelp(row)
        end
    end)
    self.compare = button("secondary", L.experienceCompare, function()
        local row = self.selectedQuest
        local item = addon.Activities and addon.Activities.recommendedItem(row)
        if item and self.openUpgrade and addon.pageAvailable("upgrades") then
            self.openUpgrade(row, item)
        end
    end)
    self.questPanel, self.questScroll, self.questContent = panel, scroll, content
end

-- The reward renderer, once it is loaded (light test hosts add it late).
function View:ensureDetails()
    if not self.details and addon.ActivityDetails and self.detailsHost then
        local core = self.core
        self.details = addon.ActivityDetails.new(self.detailsHost, core.platform, function()
            return core.upgrades
        end)
    end
    return self.details
end

-- Two rows of half-width buttons at the bottom of the quest column; a row
-- with one visible button gives it the whole width.
function View:arrangeButtons()
    local sizes, panel = Theme.sizes, self.questPanel
    local rows = { { self.trackQuest, self.journal }, { self.help, self.compare } }
    local y = sizes.panelPadding
    for index = #rows, 1, -1 do
        local visible = {}
        for _, control in ipairs(rows[index]) do
            if control:IsShown() then
                visible[#visible + 1] = control
            end
        end
        for position, control in ipairs(visible) do
            control:ClearAllPoints()
            if #visible == 1 then
                control:SetPoint("BOTTOMLEFT", sizes.panelPadding, y)
                control:SetPoint("BOTTOMRIGHT", -sizes.panelPadding, y)
            elseif position == 1 then
                control:SetPoint("BOTTOMLEFT", sizes.panelPadding, y)
                control:SetPoint("RIGHT", panel, "BOTTOM", -4, 0)
            else
                control:SetPoint("BOTTOMRIGHT", -sizes.panelPadding, y)
                control:SetPoint("LEFT", panel, "BOTTOM", 4, 0)
            end
        end
        if #visible > 0 then
            y = y + sizes.compactButton + 8
        end
    end
end

function View:arrangeQuest(width)
    width = width or self.questScroll:GetWidth()
    if type(width) ~= "number" or width < 2 then
        return
    end
    self.questContent:SetWidth(width)
    local y = 0
    for _, key in ipairs({ "state", "zone", "place" }) do
        local fact = self.facts[key]
        if fact:IsShown() then
            fact:ClearAllPoints()
            fact:SetPoint("TOPLEFT", 0, -y)
            fact:SetPoint("TOPRIGHT", 0, -y)
            y = y + 26
        end
    end
    self:fitPlace(width)
    self.factsRule:ClearAllPoints()
    self.factsRule:SetPoint("TOPLEFT", Theme.sizes.panelPadding - 1, -(y + 4))
    self.factsRule:SetPoint("TOPRIGHT", -4, -(y + 4))
    y = y + 12
    self.detailsHost:ClearAllPoints()
    self.detailsHost:SetPoint("TOPLEFT", 0, -y)
    if self.details then
        self.details:arrange(width)
    end
    self.questContent:SetHeight(math.max(1, y + (self.detailsHost:GetHeight() or 0)))
end

function View:refreshQuest(selected, force)
    local panel, platform = self.questPanel, self.core.platform
    Theme.setText(panel.title, selected and addon.Widgets.display(selected.name) or "")
    self.questScroll:SetShown(selected ~= nil)
    local journal = selected and self:inJournal(selected)
    local mapped = selected and canOpenMap(platform)
    local place, stage
    if selected and navigation() then
        place, stage = navigation().questPlace(platform, selected.id, selected)
    end
    local fighting = inCombat(platform)
    -- Always there for a quest of the journal: one without a place says how
    -- to go on.
    self.trackQuest:SetShown(selected ~= nil and (journal or mapped and place) and true or false)
    Theme.allow(self.trackQuest, not fighting, L.why.combat)
    local native = journal and self:canOpenJournal()
    self.journal:SetShown(native or not journal and mapped and selected.map ~= nil or false)
    Theme.allow(self.journal, not fighting, L.why.combat)
    Theme.setText(self.journal, native and L.activityOpenQuest or L.activityOpenMap)
    self.help:SetShown(
        journal and not selected.ready and self.openHelp ~= nil and addon.pageAvailable("groups") or false
    )
    self.compare:SetShown(
        addon.pageAvailable("upgrades")
            and addon.Activities ~= nil
            and addon.Activities.recommendedItem(selected) ~= nil
    )
    self:arrangeButtons()
    if not selected then
        return
    end
    local state = questState(selected)
    local facts = self.facts
    Theme.setChip(
        facts.state.chip,
        (evidenceStyles[state] or evidenceStyles.offer)[1],
        state == "offer" and L.experienceOffer or L.rewardQuestEvidence[state]
    )
    facts.state.value:SetText("")
    local area = selected.area and addon.Widgets.display(selected.area)
        or selected.map and addon.NameCatalog.zoneName(platform, selected.map)
    facts.zone:SetShown(area ~= nil)
    Theme.setText(facts.zone.value, area and addon.Widgets.display(area) or "")
    self:showPlace(place, stage)
    if self:ensureDetails() then
        self.details:set(selected)
        -- The facts above already say where the quest is and its state.
        local sections = {}
        for _, section in ipairs(self.details.sections or {}) do
            if section.caption ~= L.activityDetailNext then
                sections[#sections + 1] = section
            end
        end
        if self.details.sections then
            self.details.sections = sections
        end
    end
    self:arrangeQuest()
    if force then
        self.questScroll:SetVerticalScroll(0)
    end
end

-- Who takes, asks or gives the quest and where, with the gate of a dungeon when
-- it is inside one: then "Portami qui" leads to the entrance.
function View:showPlace(place, stage)
    local fact, platform = self.facts.place, self.core.platform
    local inside = place and place.inside
    local parts, short = {}, nil
    if place and place.npc then
        parts[1] = addon.Widgets.display(addon.GameNames.npc(place.npc))
    end
    if type(inside) == "string" then
        local name = addon.Widgets.display(addon.DungeonCatalogue.name(platform, inside))
        short = parts[1] and parts[1] .. " · " .. name or name
        parts[#parts + 1] = L.dungeonQuestInsideOf:format(name)
    elseif inside then
        parts[#parts + 1] = L.dungeonQuestInside
    elseif stage and place then
        local zone = addon.NameCatalog.zoneName(platform, place.map)
        parts[#parts + 1] = zone and addon.Widgets.display(zone)
    end
    fact:SetShown(#parts > 0)
    fact.gate:SetShown(inside and true or false)
    Theme.setText(fact.label, L.experiencePlace[stage or "offer"])
    fact.full, fact.short = table.concat(parts, " · "), short
end

-- In a narrow window the gate alone says "inside"; what is still too long is cut.
function View:fitPlace(width)
    local fact = self.facts.place
    local gate = fact.gate:IsShown() and fact.gate:GetWidth() + 6 or 0
    local room = math.max(40, width - Theme.sizes.panelPadding - Theme.textWidth(fact.label, 7) - gate - 12)
    Theme.setText(fact.value, fact.full or "")
    if fact.short and Theme.textWidth(fact.value, 7) > room then
        Theme.setText(fact.value, fact.short)
    end
    fact.value:SetWidth(math.min(room, math.ceil(Theme.textWidth(fact.value, 7)) + 1))
end

-- Opens the quest in the journal when it is there, otherwise the map.
function View:openQuest()
    local platform, row = self.core.platform, self.selectedQuest
    if not row or inCombat(platform) then
        return
    end
    if self:inJournal(row) and self:canOpenJournal() then
        navigation().openQuest(platform, row.id)
    elseif row.map then
        navigation().openMap(platform, row.map)
    end
end

function View:inJournal(row)
    local nav = navigation()
    return nav ~= nil and nav.questStage(self.core.platform, row.id) ~= nil
end

-- Not every client has the function that opens a page of the journal. Without
-- it the quest still has its place, and the button that leads there.
function View:canOpenJournal()
    return type(self.core.platform.api.QuestMapFrame_OpenToQuestDetails) == "function"
end

function View:itemInfoUpdated(id, available)
    if available and self.details and self.selectedQuest and self.details.requested[id] then
        self.details.requested[id] = false
        self:arrangeQuest()
    end
end
