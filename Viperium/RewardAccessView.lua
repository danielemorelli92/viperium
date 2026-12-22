local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
local View = {}
View.__index = View
addon.RewardAccessView = View

local targets = { "dalaran", "scholomance", "ubrs", "onyxia", "barrow" }
local captions = {
    onyxia = "accessOnyxia",
    dalaran = "accessDalaran",
    barrow = "accessBarrow",
    ubrs = "accessUBRS",
    scholomance = "accessScholomance",
}
-- The instance each attunement opens, for the cover of the detail.
local instances = {
    dalaran = "cityOfDalaran",
    scholomance = "scholomance",
    ubrs = "upperBlackrockSpire",
    onyxia = "onyxiasLair",
    barrow = "barrowDeeps",
}
local coverHeight = 104
local stateChips = { ready = "green", locked = "grey", active = "sky", verify = "gold" }
local markers = {
    done = { "green", "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t" },
    current = { "gold" },
    todo = { "grey" },
}

-- One attunement in the left column: name, a state chip and one meta line.
local function card(parent, target, onClick)
    local control = Theme.surface(parent, onClick)
    control:SetHeight(58)
    control.lip:Hide()
    control.edges = Theme.outline(control, colors.panelEdge)
    control.chip = Theme.chip(control, "grey", "")
    control.chip:SetPoint("TOPRIGHT", -10, -9)
    control.name = Theme.text(control, "body", colors.text)
    control.name:SetPoint("TOPLEFT", 12, -11)
    control.name:SetPoint("RIGHT", control.chip, "LEFT", -6, 0)
    control.name:SetWordWrap(false)
    control.name:SetText(L[captions[target]])
    control.meta = Theme.text(control, "meta", colors.secondary)
    control.meta:SetPoint("TOPLEFT", 12, -34)
    control.meta:SetPoint("RIGHT", -10, 0)
    control.meta:SetWordWrap(false)
    control.meta:SetText(L.accessCardMeta[target])
    return control
end

function View.new(core, frame, heading)
    local sizes = Theme.sizes
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -sizes.padX, 18)
    local self = setmetatable({ core = core, pane = pane, target = "onyxia", cards = {}, known = {} }, View)
    local column = CreateFrame("Frame", nil, pane)
    column:SetPoint("TOPLEFT")
    column:SetPoint("BOTTOMLEFT")
    column:SetWidth(270)
    self.column = column
    for index, target in ipairs(targets) do
        local control = card(column, target, function()
            self.target = target
            self:refresh(true)
        end)
        control:SetPoint("TOPLEFT", 0, -(index - 1) * 66)
        control:SetPoint("TOPRIGHT", 0, -(index - 1) * 66)
        self.cards[target] = control
        self[target] = control
    end
    local detail = Theme.panel(pane, "")
    detail:SetPoint("TOPLEFT", column, "TOPRIGHT", sizes.gap, 0)
    detail:SetPoint("BOTTOMRIGHT")
    self.detail = detail
    -- The steps scroll inside the panel when the window is short.
    -- A picture of the instance on top of the steps.
    local cover = addon.Art.banner(detail.body, core.platform, Theme.hex("#19261F"), true)
    cover:SetPoint("TOPLEFT", detail.header, "BOTTOMLEFT", 0, -1)
    cover:SetPoint("TOPRIGHT", detail.header, "BOTTOMRIGHT", 0, -1)
    cover:SetHeight(coverHeight)
    self.cover = cover
    local scroll = CreateFrame("ScrollFrame", nil, detail.body, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -(coverHeight - sizes.panelPadding + 10))
    scroll:SetPoint("BOTTOMRIGHT", -22, 0)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(300, 300)
    scroll:SetScrollChild(content)
    self.scroll, self.content = scroll, content
    scroll:SetScript("OnSizeChanged", function(_, width)
        if type(width) == "number" and width > 0 then
            content:SetWidth(width)
            if self.fresh then
                self:refresh(true)
            end
        end
    end)
    -- The column narrows a little with the window, down to 216.
    pane:SetScript("OnSizeChanged", function(_, width)
        if type(width) == "number" and width > 0 then
            column:SetWidth(math.max(216, math.min(270, math.floor(width * 0.34))))
        end
    end)
    self.chips = { Theme.chip(content, "grey", ""), Theme.chip(content, "grey", "") }
    self.chips[1]:SetPoint("TOPLEFT")
    self.chips[2]:SetPoint("LEFT", self.chips[1], "RIGHT", 6, 0)
    self.stepsTitle = Theme.text(content, "label", colors.muted)
    self.stepsTitle:SetText(L.accessSteps:upper())
    self.steps = {}
    return self
end

function View:step(index)
    local step = self.steps[index]
    if step then
        return step
    end
    step = CreateFrame("Frame", nil, self.content)
    step.marker = CreateFrame("Frame", nil, step)
    step.marker:SetSize(26, 26)
    step.marker:SetPoint("TOPLEFT")
    step.marker.fill = Theme.rectangle(step.marker, colors.content)
    step.marker.fill:SetAllPoints()
    step.marker.edges = Theme.outline(step.marker, colors.gold)
    step.marker.label = Theme.text(step.marker, "body", colors.gold)
    step.marker.label:SetPoint("CENTER")
    step.text = Theme.text(step, "body", colors.text)
    step.text:SetPoint("TOPLEFT", 38, -5)
    step.text:SetPoint("RIGHT")
    step.text:SetWordWrap(true)
    step.meta = Theme.text(step, "meta", colors.muted)
    step.meta:SetPoint("TOPLEFT", step.text, "BOTTOMLEFT", 0, -3)
    step.meta:SetPoint("RIGHT")
    step.meta:SetWordWrap(true)
    self.steps[index] = step
    return step
end

-- The callout under the steps: what is missing and, where the place is
-- known, "Mostra sulla mappa" on its zone (no waypoint: no verified point).
function View:makeCallout()
    local callout = CreateFrame("Frame", nil, self.content)
    callout:SetHeight(56)
    Theme.rectangle(callout, { 0, 0, 0, 0.12 }):SetAllPoints()
    callout.edges = Theme.outline(callout, Theme.hex("#9C7F48", 0.7))
    callout.text = Theme.text(callout, "body", colors.secondary)
    callout.text:SetPoint("LEFT", 14, 0)
    callout.text:SetWordWrap(false)
    callout.button = Theme.actionButton(callout, "primary", L.accessShowMap, 158, function()
        local map = self.calloutMap
        if map then
            addon.Navigation.openMap(self.core.platform, map)
        end
    end, Theme.sizes.compactButton)
    callout.button:SetPoint("RIGHT", -14, 0)
    callout.text:SetPoint("RIGHT", callout.button, "LEFT", -10, 0)
    self.callout = callout
    return callout
end

-- Renders the chips, the step list and the callout; info steps carry no
-- marker. A step shows `title` and one `meta` line when given, else `text`.
function View:render(chips, items, callout)
    local parts = {}
    for index, chip in ipairs(self.chips) do
        local data = chips[index]
        chip:SetShown(data ~= nil)
        if data then
            Theme.setChip(chip, data[1], data[2])
            parts[#parts + 1] = data[2]
        end
    end
    -- The second chip wraps under the first in a narrow panel.
    local room = self.content:GetWidth() or 300
    local wrap = #chips > 1 and (self.chips[1]:GetWidth() or 0) + 6 + (self.chips[2]:GetWidth() or 0) > room
    self.chips[2]:ClearAllPoints()
    if wrap then
        self.chips[2]:SetPoint("TOPLEFT", 0, -26)
    else
        self.chips[2]:SetPoint("LEFT", self.chips[1], "RIGHT", 6, 0)
    end
    local chipsHeight = #chips > 0 and (wrap and 60 or 34) or 0
    self.stepsTitle:ClearAllPoints()
    self.stepsTitle:SetPoint("TOPLEFT", 0, -chipsHeight)
    local y = chipsHeight + 22
    local number = 0
    for index, item in ipairs(items) do
        local step = self:step(index)
        step:ClearAllPoints()
        step:SetPoint("TOPLEFT", 0, -y)
        step:SetPoint("RIGHT", self.content, "RIGHT")
        local style = markers[item.state]
        step.marker:SetShown(style ~= nil)
        step.text:ClearAllPoints()
        step.text:SetPoint("TOPLEFT", style and 38 or 0, style and -5 or 0)
        step.text:SetPoint("RIGHT")
        if style then
            number = number + 1
            local palette = Theme.chipStyles[style[1]]
            step.marker.fill:SetColorTexture(unpack(item.state == "todo" and { 0, 0, 0, 0 } or palette[1]))
            Theme.setOutline(step.marker.edges, palette[2])
            step.marker.label:SetTextColor(unpack(palette[2]))
            Theme.setText(step.marker.label, style[2] or tostring(number))
        end
        local todo = item.state == "todo"
        step.text:SetTextColor(
            unpack(item.state == "info" and colors.secondary or todo and colors.secondary or colors.text)
        )
        Theme.setText(step.text, item.title or item.text)
        Theme.font(step.text, item.state == "info" and "meta" or "body")
        step.meta:SetShown(item.meta ~= nil)
        Theme.setText(step.meta, item.meta or "")
        local textHeight = step.text:GetStringHeight() or 14
        local metaHeight = item.meta and (step.meta:GetStringHeight() or 12) + 3 or 0
        local height = math.max(style and 28 or 14, textHeight + metaHeight + (style and 8 or 2))
        step:SetHeight(height)
        step:Show()
        y = y + height + (style and 12 or 8)
        parts[#parts + 1] = item.text or item.title
        if item.meta and item.text == nil then
            parts[#parts] = parts[#parts] .. " · " .. item.meta
        end
    end
    for index = #items + 1, #self.steps do
        self.steps[index]:Hide()
    end
    local box = self.callout
    if callout then
        box = box or self:makeCallout()
        box:ClearAllPoints()
        box:SetPoint("TOPLEFT", 0, -(y + 4))
        box:SetPoint("RIGHT", self.content, "RIGHT")
        Theme.setText(box.text, callout.text)
        self.calloutMap = callout.map
        local mappable = callout.map ~= nil
            and addon.Navigation
            and addon.Navigation.canOpenMap(self.core.platform)
        box.button:SetShown(mappable == true)
        box:Show()
        y = y + 4 + 56 + 8
        parts[#parts + 1] = callout.text
    elseif box then
        box:Hide()
        self.calloutMap = nil
    end
    self.content:SetHeight(math.max(1, y))
    self.text = table.concat(parts, "\n")
end

-- A guide key as a step: title and meta from accessGuideSteps.
local function guideStep(key, state)
    local split = L.accessGuideSteps[key]
    return { text = L[key], title = split and split[1], meta = split and split[2], state = state }
end

--- The detail panel's visible text: chips, then steps.
function View:detailText()
    return self.text or ""
end

function View:refresh(force)
    local core, owner = self.core, self.core.character
    if not force and self.fresh and self.owner == owner and self.guild == core.guild then
        return
    end
    if self.owner ~= owner or self.guild ~= core.guild then
        self.lastDalaran, self.known = nil, {}
    end
    self.fresh, self.owner, self.guild = true, owner, core.guild
    for target, control in pairs(self.cards) do
        local selected = target == self.target
        control.fill:SetColorTexture(unpack(selected and colors.selected or colors.surface))
        Theme.setOutline(control.edges, selected and colors.selectedEdge or colors.panelEdge)
        control:SetEnabled(not selected)
        local known = self.known[target]
        control.chip:SetShown(known ~= nil or L.accessCardChip[target] ~= nil)
        if known then
            Theme.setChip(control.chip, known[1], known[2])
        elseif L.accessCardChip[target] then
            Theme.setChip(control.chip, "gold", L.accessCardChip[target])
        end
    end
    Theme.setText(self.detail.title, L[captions[self.target]])
    local subject = addon.Art.dungeonSubject(instances[self.target])
    if not (self.cover.subject and subject and self.cover.subject.dungeonKey == subject.dungeonKey) then
        self.cover:set(subject)
    end
    if not core:verified() then
        self.lastDalaran = nil
        self:render({}, { { text = L.unavailable, state = "info" } })
        return
    end
    local target = self.target
    if target == "ubrs" or target == "scholomance" then
        local ubrs = target == "ubrs"
        self:render({ { "gold", L.accessDungeonLevels } }, {
            guideStep(ubrs and "accessUBRSGate" or "accessScholomanceGate", "todo"),
            { text = ubrs and L.accessUBRSAlternative or L.accessScholomanceAlternatives, state = "info" },
            { text = L.accessDungeonGateUnknown, state = "info" },
        }, {
            text = L.accessEntrance:format(ubrs and L.accessPlaces.blackrock or L.accessPlaces.caerDarrow),
            map = ubrs and 1428 or 1422,
        })
        return
    end
    if target == "barrow" then
        self:render({ { "gold", L.accessBarrowLevel } }, {
            guideStep("accessBarrowBroochGuide", "todo"),
            guideStep("accessBarrowFinalGate", "todo"),
            { text = L.accessBarrowEntrance, state = "info" },
            { text = L.accessBarrowGateUnknown, state = "info" },
        })
        return
    end
    if target == "dalaran" then
        local data = addon.RewardDalaran.read(core.platform)
        local items = {}
        local hasKey = data.keyCount and data.keyCount > 0
        local observed = {}
        for _, quest in ipairs(data.activeQuests) do
            observed[#observed + 1] = quest
            items[#items + 1] = {
                text = (quest.turnIn and L.accessTurnInStep or L.accessActiveStep):format(quest.title),
                title = quest.title,
                meta = quest.turnIn and L.accessStepMeta.turnIn or L.accessStepMeta.active,
                state = "current",
            }
        end
        local last = self.lastDalaran
        if data.faction and last and data.faction == last.faction then
            for _, quest in ipairs(last.quests) do
                if not data.journal or data.journal[quest.id] == nil then
                    items[#items + 1] = {
                        text = L.accessDalaranLastQuest:format(quest.title),
                        title = quest.title,
                        meta = L.accessStepMeta.last,
                        state = "todo",
                    }
                    observed[#observed + 1] = quest
                end
            end
        end
        self.lastDalaran = { faction = data.faction, quests = observed }
        if data.guide and #observed == 0 and not hasKey then
            items[#items + 1] = guideStep(data.guide, "todo")
        end
        table.insert(items, 1, {
            text = data.keyCount == nil and L.accessDalaranKeyUnknown
                or hasKey and L.accessDalaranKeyFound
                or L.accessDalaranKeyMissing,
            title = L.accessDalaranKeyTitle,
            meta = L.accessStepMeta[data.keyCount == nil and "unknown" or hasKey and "found" or "missing"],
            state = hasKey and "done" or data.keyCount == nil and "info" or "todo",
        })
        items[#items + 1] = { text = L.accessDalaranGate, state = "info" }
        items[#items + 1] = { text = L.accessDalaranGateAlternatives, state = "info" }
        local chip = hasKey and { "green", L.accessKeyChip }
            or #data.activeQuests > 0 and { "sky", L.accessInProgress }
        self.known.dalaran = chip or nil
        self.cards.dalaran.chip:SetShown(chip ~= nil)
        if chip then
            Theme.setChip(self.cards.dalaran.chip, chip[1], chip[2])
        end
        -- Tarren Mill and Southshore, where both routes start, are in Hillsbrad.
        self:render(
            {},
            items,
            not hasKey and data.keyCount ~= nil and { text = L.accessMissingKey, map = 1424 }
        )
        return
    end
    local access = addon.RewardAccess.readOnyxia(core.platform, true)
    local chips = { { stateChips[access.status] or "grey", L.accessState[access.status] } }
    -- No amulet and a starting direction: the chain is still to begin.
    if access.status == "verify" and access.amulets == 0 and access.guide then
        chips[1] = { "grey", L.accessStateStart }
    end
    if access.level then
        chips[2] = {
            access.level >= access.minimum and "green" or "gold",
            L.accessLevel:format(access.level, access.minimum),
        }
    end
    local items = {
        {
            text = access.amulets == nil and L.accessAmuletUnknown
                or access.amulets > 0 and L.accessAmuletFound
                or L.accessAmuletMissing,
            title = L.accessAmuletTitle,
            meta = L.accessStepMeta[access.amulets == nil and "unknown" or access.amulets > 0 and "found" or "missing"],
            state = access.amulets and access.amulets > 0 and "done"
                or access.amulets == nil and "info"
                or "todo",
        },
    }
    if not access.level then
        items[#items + 1] = { text = L.accessLevelUnknown, state = "info" }
    end
    if access.step then
        items[#items + 1] = {
            text = (access.turnIn and L.accessTurnInStep or L.accessActiveStep):format(access.step),
            title = access.step,
            meta = access.turnIn and L.accessStepMeta.turnIn or L.accessStepMeta.active,
            state = "current",
        }
    elseif access.guide then
        items[#items + 1] = guideStep(access.guide, "todo")
    end
    self.known.onyxia = chips[1]
    Theme.setChip(self.cards.onyxia.chip, chips[1][1], chips[1][2])
    self.cards.onyxia.chip:Show()
    -- Where the next step starts: Kargath (Badlands) or Blackrock Mountain
    -- and Morgan's Vigil (Burning Steppes). No map for the bank reminder.
    local places =
        { accessOnyxiaHordeStart = 1418, accessOnyxiaAllianceStart = 1428, accessOnyxiaHordeNext = 1428 }
    local callout = access.amulets == 0
        and not access.step
        and { text = L.accessMissingAmulet, map = places[access.guide] }
    self:render(chips, items, callout)
end
