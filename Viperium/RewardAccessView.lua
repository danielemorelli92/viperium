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
View.captions = captions
-- The instance each access opens, for the cover of the detail.
local instances = {
    dalaran = "cityOfDalaran",
    scholomance = "scholomance",
    ubrs = "upperBlackrockSpire",
    onyxia = "onyxiasLair",
    barrow = "barrowDeeps",
}
local coverHeight, shortCover = 104, 56
local stateChips = { ready = "green", locked = "grey", active = "sky", verify = "gold" }
local markers = {
    done = { "green", "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t" },
    current = { "gold" },
    todo = { "grey" },
}

-- One access in the left column: name, a state chip and one meta line.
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
    pane:SetScript("OnSizeChanged", function(_, width, height)
        if type(height) == "number" and height > 0 then
            -- A short window leaves more room to the steps.
            local tall = height < 400 and shortCover or coverHeight
            cover:SetHeight(tall)
            scroll:SetPoint("TOPLEFT", 0, -(tall - sizes.panelPadding + 10))
        end
        if type(width) == "number" and width > 0 then
            column:SetWidth(math.max(216, math.min(270, math.floor(width * 0.34))))
        end
    end)
    self.chips = { Theme.chip(content, "grey", ""), Theme.chip(content, "grey", "") }
    self.chips[1]:SetPoint("TOPLEFT")
    self.chips[2]:SetPoint("LEFT", self.chips[1], "RIGHT", 6, 0)
    self.stepsTitle = Theme.text(content, "label", colors.muted)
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
-- known, "Mostra sulla mappa" on its zone (a waypoint only for a quest in the journal).
function View:makeCallout()
    local callout = CreateFrame("Frame", nil, self.content)
    Theme.rectangle(callout, { 0, 0, 0, 0.12 }):SetAllPoints()
    callout.edges = Theme.outline(callout, Theme.hex("#9C7F48", 0.7))
    callout.text = Theme.text(callout, "body", colors.secondary)
    callout.button = Theme.actionButton(callout, "primary", L.accessShowMap, 158, function()
        local map, quest = self.calloutMap, self.calloutQuest
        if map then
            -- The mark of a quest in the journal, else the zone of the step.
            local zone = { map = map }
            local place = quest and addon.Navigation.questPlace(self.core.platform, quest, zone, zone) or zone
            addon.WorldMap.open(self.core.platform, place.map, place.x, place.y, place.npc)
        end
    end, Theme.sizes.compactButton)
    self.callout = callout
    return callout
end

-- Shows the callout at `y` and returns the height reached. In a narrow panel
-- the button goes under the text.
function View:placeCallout(callout, y)
    local box = self.callout or self:makeCallout()
    local mappable = callout.map ~= nil
        and addon.Navigation ~= nil
        and addon.Navigation.canOpenMap(self.core.platform) == true
    local stacked = mappable and (self.content:GetWidth() or 300) < 340
    local height = stacked and 96 or 56
    box:ClearAllPoints()
    box:SetPoint("TOPLEFT", 0, -y)
    box:SetPoint("RIGHT", self.content, "RIGHT")
    box:SetHeight(height)
    box.text:ClearAllPoints()
    box.button:ClearAllPoints()
    box.text:SetWordWrap(stacked)
    if stacked then
        box.text:SetPoint("TOPLEFT", 14, -12)
        box.text:SetPoint("RIGHT", -14, 0)
        box.button:SetPoint("BOTTOMLEFT", 14, 10)
    else
        box.button:SetPoint("RIGHT", -14, 0)
        box.text:SetPoint("LEFT", 14, 0)
        box.text:SetPoint("RIGHT", mappable and box.button or box, mappable and "LEFT" or "RIGHT", -10, 0)
    end
    Theme.setText(box.text, callout.text)
    self.calloutMap, self.calloutQuest = callout.map, callout.quest
    box.button:SetShown(mappable)
    box:Show()
    return y + height + 8
end

-- Renders the chips, the step list and the callout; info steps carry no
-- marker, a heading item starts a second section. A step shows `title` and one `meta` line when given, else `text`.
function View:render(chips, items, callout, title)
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
    Theme.setText(self.stepsTitle, (title or L.accessSteps):upper())
    self.stepsTitle:ClearAllPoints()
    self.stepsTitle:SetPoint("TOPLEFT", 0, -chipsHeight)
    local y = chipsHeight + 22
    local number, placed = 0, false
    for index, item in ipairs(items) do
        local step = self:step(index)
        local heading = item.state == "heading"
        y = y + (heading and 6 or 0)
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
            unpack(
                heading and colors.muted or (item.state == "info" or todo) and colors.secondary or colors.text
            )
        )
        Theme.setText(step.text, heading and item.text:upper() or item.title or item.text)
        Theme.font(step.text, heading and "label" or item.state == "info" and "meta" or "body")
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
        -- Under the heading, in sight without scrolling a long route.
        if heading and callout then
            y, placed = self:placeCallout(callout, y) + 4, true
            parts[#parts + 1] = callout.text
        end
    end
    for index = #items + 1, #self.steps do
        self.steps[index]:Hide()
    end
    if callout and not placed then
        y = self:placeCallout(callout, y + 4)
        parts[#parts + 1] = callout.text
    elseif self.callout and not callout then
        self.callout:Hide()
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

-- The section "Come averla per te": every step of the key's route with this
-- character's progress. `notes` replaces a step's text and state (Dalaran).
local function addRoute(items, route, target, notes)
    items[#items + 1] = { text = L.accessOwnKeyTitle, state = "heading" }
    for index, step in ipairs(route.steps) do
        local copy, note = L.accessKeyRoutes[target][index], notes and notes[index]
        local state = note and step.state ~= "done" and note.state or step.state
        local meta = note and note.meta or state == "current" and L.accessStepMeta.active
        items[#items + 1] = {
            text = note and note.text,
            title = copy[1],
            meta = state ~= "done" and meta and meta .. " · " .. copy[2] or copy[2],
            state = state,
        }
    end
    if #route.steps == 0 then
        items[#items + 1] = { text = L.accessHordeOnly, state = "info" }
    end
end

local function nextStop(route, target)
    local step = route.next and route.steps[route.next]
    if step and step.map then
        return {
            text = L.accessNextStop:format(L.accessKeyRoutes[target][route.next][3]),
            map = step.map,
            quest = step.quest,
        }
    end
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
    -- One key opens for everybody: that first, then how to get your own.
    local shared = ({
        ubrs = { L.accessDungeonLevels, L.accessUBRSGate, L.accessUBRSAlternative },
        scholomance = { L.accessDungeonLevels, L.accessScholomanceGate, L.accessScholomanceAlternatives },
        barrow = { L.accessBarrowLevel, L.accessBarrowEntrance, L.accessBarrowFinalGate },
    })[target]
    if shared then
        local route = addon.RewardKeys.read(core.platform, target)
        local chip = route.hasKey and { "green", L.accessKeyChip } or nil
        self.known[target] = chip
        if chip then
            Theme.setChip(self.cards[target].chip, chip[1], chip[2])
        end
        local items = { { text = shared[2], state = "info" }, { text = shared[3], state = "info" } }
        addRoute(items, route, target)
        local entrance = target ~= "barrow"
            and {
                text = L.accessEntrance:format(
                    target == "ubrs" and L.accessPlaces.blackrock or L.accessPlaces.caerDarrow
                ),
                map = target == "ubrs" and 1428 or 1422,
            }
        self:render(
            { { "gold", shared[1] }, chip },
            items,
            nextStop(route, target) or entrance,
            L.accessGroupTitle
        )
        return
    end
    if target == "dalaran" then
        local data = addon.RewardDalaran.read(core.platform)
        local route = addon.RewardKeys.read(core.platform, "dalaran")
        local items = {}
        local hasKey = data.keyCount and data.keyCount > 0
        -- Horde: a quest of the log marks its step of the route.
        local observed, notes = {}, {}
        local function add(quest, item)
            observed[#observed + 1] = quest
            for index, step in ipairs(addon.RewardKeys.routes.dalaran.steps) do
                for _, id in ipairs(#route.steps > 0 and step.quests or {}) do
                    if id == quest.id then
                        local other = notes[index]
                        if other then
                            item.text = other.text .. "\n" .. item.text
                        end
                        notes[index] = item
                        return
                    end
                end
            end
            items[#items + 1] = item
        end
        for _, quest in ipairs(data.activeQuests) do
            add(quest, {
                text = (quest.turnIn and L.accessTurnInStep or L.accessActiveStep):format(quest.title),
                title = quest.title,
                meta = quest.turnIn and L.accessStepMeta.turnIn or L.accessStepMeta.active,
                state = "current",
            })
        end
        local last = self.lastDalaran
        if data.faction and last and data.faction == last.faction then
            for _, quest in ipairs(last.quests) do
                if not data.journal or data.journal[quest.id] == nil then
                    add(quest, {
                        text = L.accessDalaranLastQuest:format(quest.title),
                        title = quest.title,
                        meta = L.accessStepMeta.last,
                        state = "todo",
                    })
                end
            end
        end
        self.lastDalaran = { faction = data.faction, quests = observed }
        if data.guide and #observed == 0 and not hasKey then
            items[#items + 1] = guideStep(data.guide, "todo")
        end
        table.insert(items, 1, { text = L.accessDalaranGate, state = "info" })
        table.insert(items, 2, { text = L.accessDalaranGateAlternatives, state = "info" })
        if #route.steps > 0 then
            addRoute(items, route, "dalaran", notes)
        else
            table.insert(items, 3, { text = L.accessOwnKeyTitle, state = "heading" })
        end
        local keyChip = hasKey and { "green", L.accessDalaranKeyFound }
            or {
                data.keyCount and "grey" or "gold",
                data.keyCount and L.accessDalaranKeyMissing or L.accessDalaranKeyUnknown,
            }
        local chip = hasKey and { "green", L.accessKeyChip }
            or #data.activeQuests > 0 and { "sky", L.accessInProgress }
        self.known.dalaran = chip or nil
        self.cards.dalaran.chip:SetShown(chip ~= nil)
        if chip then
            Theme.setChip(self.cards.dalaran.chip, chip[1], chip[2])
        end
        -- Tarren Mill and Southshore, where both routes start, are in Hillsbrad.
        self:render(
            { keyChip },
            items,
            not hasKey
                and data.keyCount ~= nil
                and (nextStop(route, "dalaran") or { text = L.accessMissingKey, map = 1424 }),
            L.accessGroupTitle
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
