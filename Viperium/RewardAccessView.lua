local _, addon = ...
local L, Theme = addon.L, addon.Theme
local View = {}
View.__index = View
addon.RewardAccessView = View

function View.new(core, frame, heading, back)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -12)
    pane:SetPoint("BOTTOMRIGHT", -44, 18)
    local self = setmetatable({ core = core, pane = pane }, View)
    local previous = Theme.button(pane, L.overview, 110, 26, back, true)
    previous:SetPoint("TOPLEFT", 0, 0)
    local reload = Theme.button(pane, L.rewardRefresh, 110, 26, function()
        self:refresh(true)
    end, true)
    reload:SetPoint("LEFT", previous, "RIGHT", 8, 0)
    local onyxia = Theme.button(pane, L.accessOnyxia, 138, 26, function()
        self.target = "onyxia"
        self:refresh(true)
    end, true)
    onyxia:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -12)
    local dalaran = Theme.button(pane, L.accessDalaran, 138, 26, function()
        self.target = "dalaran"
        self:refresh(true)
    end, true)
    dalaran:SetPoint("LEFT", onyxia, "RIGHT", 8, 0)
    local barrow = Theme.button(pane, L.accessBarrow, 138, 26, function()
        self.target = "barrow"
        self:refresh(true)
    end, true)
    barrow:SetPoint("LEFT", dalaran, "RIGHT", 8, 0)
    self.onyxia, self.dalaran, self.barrow, self.target = onyxia, dalaran, barrow, "onyxia"
    local ubrs = Theme.button(pane, L.accessUBRS, 138, 26, function()
        self.target = "ubrs"
        self:refresh(true)
    end, true)
    ubrs:SetPoint("TOPLEFT", onyxia, "BOTTOMLEFT", 0, -8)
    local scholomance = Theme.button(pane, L.accessScholomance, 138, 26, function()
        self.target = "scholomance"
        self:refresh(true)
    end, true)
    scholomance:SetPoint("LEFT", ubrs, "RIGHT", 8, 0)
    self.ubrs, self.scholomance = ubrs, scholomance
    local body = Theme.label(pane, "GameFontHighlight", Theme.colors.text)
    body:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, -116)
    body:SetPoint("TOPRIGHT", pane, "TOPRIGHT", 0, -116)
    body:SetJustifyH("LEFT")
    body:SetWordWrap(true)
    self.body = body
    return self
end

function View:refresh(force)
    local core, owner = self.core, self.core.character
    if not force and self.fresh and self.owner == owner and self.guild == core.guild then
        return
    end
    if self.owner ~= owner or self.guild ~= core.guild then
        self.lastDalaran = nil
    end
    self.fresh, self.owner, self.guild = true, owner, core.guild
    if not core:verified() then
        self.lastDalaran = nil
        Theme.setText(self.body, L.unavailable)
        return
    end
    self.onyxia:SetEnabled(self.target ~= "onyxia")
    self.dalaran:SetEnabled(self.target ~= "dalaran")
    self.barrow:SetEnabled(self.target ~= "barrow")
    self.ubrs:SetEnabled(self.target ~= "ubrs")
    self.scholomance:SetEnabled(self.target ~= "scholomance")
    if self.target == "ubrs" or self.target == "scholomance" then
        local ubrs = self.target == "ubrs"
        Theme.setText(
            self.body,
            table.concat({
                L.accessDungeonRecommended,
                ubrs and L.accessUBRSGate or L.accessScholomanceGate,
                ubrs and L.accessUBRSAlternative or L.accessScholomanceAlternatives,
                L.accessDungeonGateUnknown,
            }, "\n")
        )
        return
    end
    if self.target == "barrow" then
        Theme.setText(
            self.body,
            table.concat({
                L.accessBarrowEntrance,
                L.accessBarrowFinalGate,
                L.accessBarrowBroochGuide,
                L.accessBarrowGateUnknown,
            }, "\n")
        )
        return
    end
    if self.target == "dalaran" then
        local data = addon.RewardDalaran.read(core.platform)
        local lines = {
            L.accessDalaranGate,
            data.keyCount == nil and L.accessDalaranKeyUnknown
                or data.keyCount > 0 and L.accessDalaranKeyFound
                or L.accessDalaranKeyMissing,
            L.accessDalaranGateAlternatives,
        }
        for _, quest in ipairs(data.activeQuests) do
            lines[#lines + 1] = (quest.turnIn and L.accessTurnInStep or L.accessActiveStep):format(
                quest.title
            )
        end
        local last = self.lastDalaran
        local observed = {}
        for _, quest in ipairs(data.activeQuests) do
            observed[#observed + 1] = quest
        end
        if data.faction and last and data.faction == last.faction then
            for _, quest in ipairs(last.quests) do
                if not data.journal or data.journal[quest.id] == nil then
                    lines[#lines + 1] = L.accessDalaranLastQuest:format(quest.title)
                    observed[#observed + 1] = quest
                end
            end
        end
        self.lastDalaran = { faction = data.faction, quests = observed }
        if data.guide and #observed == 0 and not (data.keyCount and data.keyCount > 0) then
            lines[#lines + 1] = L[data.guide]
        end
        Theme.setText(self.body, table.concat(lines, "\n"))
        return
    end
    local access = addon.RewardAccess.readOnyxia(core.platform, true)
    local lines = {
        L.accessState[access.status],
        access.level and L.accessLevel:format(access.level, access.minimum) or L.accessLevelUnknown,
        access.amulets == nil and L.accessAmuletUnknown
            or access.amulets > 0 and L.accessAmuletFound
            or L.accessAmuletMissing,
    }
    if access.step then
        lines[#lines + 1] = (access.turnIn and L.accessTurnInStep or L.accessActiveStep):format(access.step)
    elseif access.guide then
        lines[#lines + 1] = L[access.guide]
    end
    Theme.setText(self.body, table.concat(lines, "\n"))
end
