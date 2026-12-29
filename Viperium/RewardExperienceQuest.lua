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
    local done = nav.track(self.core, {
        quest = (stage or not row.source) and row.id or nil,
        map = place and place.map,
        x = place and place.x,
        y = place and place.y,
    })
    if done.watched or done.waypoint == "placed" then
        self.tracked[row.id] = true
    end
    local followed = done.watched or done.waypoint or done.map
    addon.Widgets.printLine((followed and L.experienceTrackDone or L.experienceTrackFailed):format(name))
    if stage and not place then
        nav.explainQuest(self.core.platform, row.id)
    end
    self:refresh(true)
    return done
end

-- "Tracciata" follows the client, so a quest untracked elsewhere can be
-- tracked again; an offer keeps the mark of its own waypoint.
function View:isTracked(row)
    local nav = navigation()
    if nav and not row.source then
        return nav.isTracked(self.core.platform, row.id)
    end
    return self.tracked[row.id] == true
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
    for index, key in ipairs({ "state", "zone", "npc" }) do
        local fact = CreateFrame("Frame", nil, content)
        fact:SetHeight(24)
        fact.label = Theme.text(fact, "meta", colors.muted)
        fact.label:SetPoint("LEFT", sizes.panelPadding - 1, 0)
        fact.label:SetText(L.experienceFacts[key])
        fact.value = Theme.text(fact, "meta", colors.text)
        fact.value:SetPoint("RIGHT", -4, 0)
        fact.value:SetJustifyH("RIGHT")
        fact.value:SetPoint("LEFT", fact.label, "RIGHT", 8, 0)
        fact.value:SetWordWrap(false)
        if key == "state" then
            fact.chip = Theme.chip(fact, "grey", "")
            fact.chip:SetPoint("RIGHT", -4, 0)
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
    for _, key in ipairs({ "state", "zone", "npc" }) do
        local fact = self.facts[key]
        if fact:IsShown() then
            fact:ClearAllPoints()
            fact:SetPoint("TOPLEFT", 0, -y)
            fact:SetPoint("TOPRIGHT", 0, -y)
            y = y + 26
        end
    end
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
    local journal = selected and not selected.source and self:inJournal(selected)
    local map = selected and selected.map and canOpenMap(platform)
    local fighting = inCombat(platform)
    self.trackQuest:SetShown(selected ~= nil and (journal or map) and true or false)
    local tracked = selected and self:isTracked(selected)
    Theme.setText(self.trackQuest, tracked and L.experienceTracked or L.experienceTrack)
    Theme.allow(self.trackQuest, not fighting and not tracked, fighting and L.why.combat)
    self.journal:SetShown(not not (journal or map))
    Theme.allow(self.journal, not fighting, L.why.combat)
    Theme.setText(self.journal, journal and L.activityOpenQuest or L.activityOpenMap)
    self.help:SetShown(journal and self.openHelp ~= nil and addon.pageAvailable("groups") or false)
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
    facts.npc:SetShown(selected.npc ~= nil)
    Theme.setText(
        facts.npc.value,
        selected.npc and addon.Widgets.display(addon.GameNames.npc(selected.npc)) or ""
    )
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

-- Opens the quest in the journal when it is there, otherwise the map.
function View:openQuest()
    local platform, row = self.core.platform, self.selectedQuest
    if not row or inCombat(platform) then
        return
    end
    if self:inJournal(row) then
        navigation().openQuest(platform, row.id)
    elseif row.map then
        navigation().openMap(platform, row.map)
    end
end

function View:inJournal(row)
    local platform = self.core.platform
    local api = platform.api
    return type(api.QuestMapFrame_OpenToQuestDetails) == "function"
        and platform:read(api.C_QuestLog and api.C_QuestLog.IsOnQuest, row.id) == true
end

function View:itemInfoUpdated(id, available)
    if available and self.details and self.selectedQuest and self.details.requested[id] then
        self.details.requested[id] = false
        self:arrangeQuest()
    end
end
