local _, addon = ...
local L, Theme = addon.L, addon.Theme
local View = {}
View.__index = View
addon.RewardEquipmentView = View

local function sourceText(source)
    if not source then
        return nil
    end
    local data = source.data
    local instance = addon.DungeonData.instances[data.dungeon]
    local name = instance and instance.names[1]
    local parts = {}
    if data.kind == "dungeon" and data.ordinaryEntrance == true and source.state == "unknown" and name then
        parts[1] = L.rewardGroupDungeonLoot:format(
            addon.Widgets.display(name),
            addon.Widgets.display(data.name or "")
        )
    else
        parts = { L.rewardSourceKind[data.kind] or L.rewardEquipment, L.rewardSourceState[source.state] }
        if name then
            parts[#parts + 1] = addon.Widgets.display(name)
        end
        if data.name and data.name ~= "" then
            parts[#parts + 1] = addon.Widgets.display(data.name)
        end
    end
    parts[#parts + 1] = L.rewardEffort[source.effort] or L.rewardUnknownEffort
    if source.effortReason then
        parts[#parts + 1] = source.effortReason
    end
    if data.detail and data.detail ~= source.effortReason then
        parts[#parts + 1] = data.detail
    end
    return table.concat(parts, " · ")
end

function View.sourceLines(source)
    local lines = { sourceText(source) }
    local data = source.data
    if data.offer then
        lines[#lines + 1] = data.offer
    end
    if data.hint then
        local hint = data.hint
        lines[#lines + 1] = hint.action and L[hint.action]:format(addon.Widgets.display(hint.name))
            or L[hint.reason]
    end
    return lines
end

local function describe(lines, row)
    -- The selector stores a comparison only when current, observed, complete and positive.
    local gain = row.comparison
            and L.rewardConfirmedComparison:format(L.upgradePointGain:format(row.comparison.delta))
        or L.rewardUnconfirmedComparison
    lines[#lines + 1] = ("%s · %s"):format(addon.Widgets.display(row.name or L.rewardUnknownItem), gain)
    for i = 1, math.min(3, #row.sources) do
        for index, text in ipairs(View.sourceLines(row.sources[i])) do
            lines[#lines + 1] = index == 1 and L.rewardAcquisitionRoute:format(text) or text
        end
    end
end

local sourceOrder = { "dungeon", "quest", "craft", "reputation", "event" }

local equipmentSlots = {
    "HeadSlot",
    "NeckSlot",
    "ShoulderSlot",
    "BackSlot",
    "ChestSlot",
    "WristSlot",
    "HandsSlot",
    "WaistSlot",
    "LegsSlot",
    "FeetSlot",
    "Finger0Slot",
    "Finger1Slot",
    "Trinket0Slot",
    "Trinket1Slot",
    "MainHandSlot",
    "SecondaryHandSlot",
    "RangedSlot",
}

local function availableKinds(cache, slot)
    local kinds = {}
    for _, variant in ipairs(cache or {}) do
        local comparison = variant.comparison
        -- buildCache retains a comparison only after the canonical gates pass.
        if comparison and comparison.slot == slot then
            for _, source in ipairs(variant.sources) do
                if source.kind then
                    kinds[source.kind] = true
                end
            end
        end
    end
    return kinds
end

function View:sourceCaption()
    local label = L.rewardSourceKind[self.kind] or L.rewardEquipmentAllSources
    return L.rewardEquipmentSource:format(label)
end

function View:render(trace)
    local result = self.result
    if not result then
        Theme.setText(self.body, L[self.reason] or L.unavailable)
        return
    end

    local projection = result
    if self.kind then
        projection = addon.RewardEquipment.project(result.cache, self.kind)
    end
    local current = type(result.current) == "table" and result.current.name
    local lines = {
        L.rewardCurrent:format(
            current and addon.Widgets.display(current)
                or (result.current == false and L.rewardEmptySlot or L.rewardUnknownItem)
        ),
        "",
    }
    local choices = projection.slots[self.slot] or {}
    for _, row in ipairs(choices) do
        describe(lines, row)
    end

    local displayed = 0
    for _, row in ipairs(projection.verify) do
        if not self.kind or (row.comparison and row.comparison.slot == self.slot) then
            describe(lines, row)
            displayed = displayed + 1
            if displayed == 3 then
                break
            end
        end
    end
    if trace then
        trace.visible = #choices + displayed
    end
    if result.pending then
        lines[#lines + 1] = L.rewardItemDataUnknown
    elseif #choices == 0 and displayed == 0 then
        lines[#lines + 1] = result.incomplete and L.rewardComparisonIncomplete or L.rewardNoConfirmed
    end
    Theme.setText(self.body, table.concat(lines, "\n"))
end

function View:updateControls()
    self.head:SetEnabled(self.slot ~= "HeadSlot")
    self.neck:SetEnabled(self.slot ~= "NeckSlot")
    self.shoulder:SetEnabled(self.slot ~= "ShoulderSlot")

    self.picker:SetEnabled(next(self.kinds) ~= nil)
    self.picker:SetDefaultText(self:sourceCaption())
    self.picker:GenerateMenu()

    self.slotPicker:SetDefaultText(L.rewardEquipmentSlot:format(L.equipmentSlots[self.slot]))
    self.slotPicker:GenerateMenu()
end

function View.new(core, frame, heading, back)
    if not addon.pageAvailable("rewardEquipment") then
        return
    end
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -12)
    pane:SetPoint("BOTTOMRIGHT", -44, 18)
    local self = setmetatable({ core = core, pane = pane }, View)
    local backButton = Theme.button(pane, L.overview, 144, 26, back, true)
    self.backButton = backButton
    backButton:SetPoint("TOPLEFT", 0, 0)
    local reload = Theme.button(pane, L.rewardRefresh, 110, 26, function()
        self:refresh(true)
    end, true)
    reload:SetPoint("LEFT", backButton, "RIGHT", 8, 0)
    local head = Theme.button(pane, L.equipmentSlots.HeadSlot, 110, 26, function()
        self.slot = "HeadSlot"
        self:refresh(true)
    end)
    head:SetPoint("TOPLEFT", backButton, "BOTTOMLEFT", 0, -12)
    local neck = Theme.button(pane, L.equipmentSlots.NeckSlot, 110, 26, function()
        self.slot = "NeckSlot"
        self:refresh(true)
    end)
    neck:SetPoint("LEFT", head, "RIGHT", 8, 0)
    local shoulder = Theme.button(pane, L.equipmentSlots.ShoulderSlot, 110, 26, function()
        self.slot = "ShoulderSlot"
        self:refresh(true)
    end)
    shoulder:SetPoint("LEFT", neck, "RIGHT", 8, 0)
    self.slot, self.head, self.neck, self.shoulder = "HeadSlot", head, neck, shoulder
    self.kinds = {}
    local picker = CreateFrame("DropdownButton", nil, pane, "WowStyle1DropdownTemplate")
    picker:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -8)
    picker:SetSize(250, 26)
    picker:SetDefaultText(self:sourceCaption())
    picker:SetSelectionText(function()
        return self:sourceCaption()
    end)

    local function selected(value)
        return self.kind == (value or nil)
    end
    local function choose(value)
        local kind = value or nil
        if kind and not self.kinds[kind] then
            return
        end
        self.kind = kind
        self:render()
    end
    function picker.buildSourceMenu(_, menu)
        menu:CreateRadio(L.rewardEquipmentAllSources, selected, choose, false)
        for _, kind in ipairs(sourceOrder) do
            if self.kinds[kind] then
                menu:CreateRadio(L.rewardSourceKind[kind], selected, choose, kind)
            end
        end
    end
    picker:SetupMenu(picker.buildSourceMenu)
    self.picker = picker

    local slotPicker = CreateFrame("DropdownButton", nil, pane, "WowStyle1DropdownTemplate")

    local function slotCaption()
        return L.rewardEquipmentSlot:format(L.equipmentSlots[self.slot])
    end

    slotPicker:SetSize(165, 26)
    slotPicker:SetPoint("LEFT", picker, "RIGHT", 8, 0)
    slotPicker:SetSelectionText(slotCaption)
    slotPicker:SetDefaultText(slotCaption())

    slotPicker:SetupMenu(function(_, menu)
        for _, slot in ipairs(equipmentSlots) do
            menu:CreateRadio(L.equipmentSlots[slot], function(value)
                return self.slot == value
            end, function(value)
                if self:selectSlot(value) then
                    self:refresh(true)
                end
            end, slot)
        end
    end)

    self.slotPicker = slotPicker
    local body = Theme.label(pane, "GameFontHighlight", Theme.colors.text)
    body:SetPoint("TOPLEFT", picker, "BOTTOMLEFT", 0, -10)
    body:SetPoint("TOPRIGHT", pane, "TOPRIGHT", 0, -112)
    body:SetJustifyH("LEFT")
    body:SetWordWrap(true)
    self.body = body
    return self
end

function View:selectSlot(slot)
    if not addon.pageAvailable("rewardEquipment") then
        return
    end
    if slot == self.slot then
        return false
    end
    for _, candidate in ipairs(equipmentSlots) do
        if candidate == slot then
            self.slot, self.kind, self.fresh = slot, nil, nil
            return true
        end
    end
    return false
end

function View:setBackLabel(label)
    Theme.setText(self.backButton, label)
end

function View:refresh(force, trace)
    if not addon.pageAvailable("rewardEquipment") then
        return
    end
    local reader = addon.RewardEquipmentReader
    local read
    local additional = false

    if self.slot == "HeadSlot" then
        read = reader.pilotHead
    elseif self.slot == "NeckSlot" then
        read = reader.pilotNeck
    elseif self.slot == "ShoulderSlot" then
        read = reader.pilotShoulder
    else
        additional = reader.supportsAdditionalSlot(self.slot)
    end

    if not read and not additional then
        self.kind = nil
        self.kinds = {}
        self.result = nil
        self.fresh = nil
        self.reason = "rewardSlotNotCovered"
        self:updateControls()
        self:render(trace)
        return
    end

    local core = self.core
    local service = core.upgrades
    local owner, guild, pending = core.character, core.guild, core.profiles.equipmentComparisonPending
    local revision, bag = service.personalRevision or 0, service.bagRevision or 0
    local profile = core.profiles:localProfile(owner)
    local professions, recipes = profile and profile.professions, profile and profile.recipes
    local progression = core.private:progression()
    local reputation = progression and progression.reputation
    if
        not force
        and self.fresh
        and self.resultSlot == self.slot
        and self.owner == owner
        and self.guild == guild
        and self.service == service
        and self.revision == revision
        and self.bag == bag
        and self.professions == professions
        and self.recipes == recipes
        and self.reputation == reputation
        and self.pending == pending
    then
        return
    end
    if self.resultSlot ~= self.slot or self.owner ~= owner or self.guild ~= guild then
        self.kind = nil
    end
    self.resultSlot = self.slot
    self.owner, self.guild, self.service, self.revision, self.bag, self.pending =
        owner, guild, service, revision, bag, pending
    self.professions, self.recipes, self.reputation = professions, recipes, reputation
    self.fresh = true
    if additional then
        self.result, self.reason = reader.readAdditionalSlot(core, self.slot, trace)
    else
        self.result, self.reason = read(core, trace)
    end

    self.kinds = availableKinds(self.result and self.result.cache, self.slot)

    if self.kind and not self.kinds[self.kind] then
        self.kind = nil
    end

    self:updateControls()
    self:render(trace)
end

-- User-initiated single refresh of the visible slot. No report is stored.
function View:diagnose()
    if not addon.pageAvailable("rewardEquipment") then
        return
    end
    local trace = {}
    self:refresh(true, trace)
    return self:equipmentReportLine(trace)
end

local function candidateSummary(trace)
    local items = {}
    for _, entry in ipairs(trace) do
        items[#items + 1] = ("%d:%s:%s"):format(entry.id, entry.outcome, tostring(entry.routes or "-"))
    end
    return table.concat(items, ", ")
end

local function collectSlot(core, slot, read)
    local trace = {}
    local result, reason = read(core, trace)
    local state = reason
        or (result and result.pending and "caricamento")
        or (result and result.incomplete and "parziale")
        or (result and "letto")
        or "ignoto"
    return ("Equip %s | slot=%s | profilo=%s | stato=%s | varianti-cache=%s | proposte=%s | da-verificare=%s | %s"):format(
        slot,
        trace.equipped or "ignoto",
        trace.profileState or "ignoto",
        state,
        result and result.cache and tostring(#result.cache) or "-",
        result and tostring(#(result.slots[slot] or {})) or "-",
        result and tostring(#result.verify) or "-",
        candidateSummary(trace)
    )
end

function View.appendEquipmentChecks(core, lines)
    if not addon.pageAvailable("rewardEquipment") then
        return
    end
    local reader = addon.RewardEquipmentReader
    lines[#lines + 1] = collectSlot(core, "ShoulderSlot", reader.pilotShoulder)
    lines[#lines + 1] = collectSlot(core, "NeckSlot", reader.pilotNeck)
end

function View:equipmentReportLine(trace)
    local kinds = 0
    for _ in pairs(self.kinds) do
        kinds = kinds + 1
    end
    local result = self.result
    local all = result and (#(result.slots[self.slot] or {}) + #result.verify) or 0
    local profileDetail = trace.slot and (" | profilo=" .. (trace.profileState or "ignoto")) or ""
    return ("Equip %s | slot=%s%s | stato=%s | filtro=%s | tutte=%d | visibili=%d | fonti=%d | %s"):format(
        self.slot,
        trace.equipped or "ignoto",
        profileDetail,
        self.reason
            or (result and result.pending and "caricamento")
            or (result and result.incomplete and "parziale")
            or "letto",
        self.kind or "tutte",
        all,
        trace.visible or 0,
        kinds,
        candidateSummary(trace)
    )
end
