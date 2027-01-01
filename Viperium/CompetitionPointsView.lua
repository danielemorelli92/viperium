local _, addon = ...
-- Gare: what gives points in the race of the form, with how many, and the
-- screen where loot and creatures are chosen (a fishing race has
-- FishingLootView instead).
local L, Widget, Model = addon.L, addon.Widgets, addon.CompetitionModel
local Theme, PageParts, Catalog = addon.Theme, addon.PageParts, addon.NameCatalog
local colors = Theme.colors
local View = addon.CompetitionView
local ui = View.ui
local panel, field, button = ui.panel, ui.field, ui.button

local function label(parent, x, y)
    local output = Theme.text(parent, "body", colors.text)
    output:SetPoint("TOPLEFT", x, y)
    output:SetPoint("TOPRIGHT", -3, y)
    output:SetJustifyV("TOP")
    return output
end

-- Points: the battleground rules as switches with their points, or the
-- loot and creature rules behind their own screen.
function View:buildPoints(body)
    self.battlegroundRows = {}
    for id = 1, #L.competitionBattlegroundRules do
        local row = CreateFrame("Frame", nil, body)
        row:SetHeight(46)
        row:SetPoint("TOPLEFT", 0, -(id - 1) * 46)
        row:SetPoint("TOPRIGHT", 0, -(id - 1) * 46)
        Theme.line(row, "BOTTOM", colors.divider)
        row.switch = Theme.button(row, "", 40, 22, function()
            local _, points = self.rules:find(Model.battleground, id)
            if points then
                self.rules:change(Model.battleground, id, nil, true)
            else
                self.message = self.rules:change(Model.battleground, id, tonumber(row.points:GetText()) or 1)
            end
            self:refresh()
        end, true)
        Theme.roundSurface(row.switch, colors.success)
        row.switch.knob = Theme.rectangle(row.switch, colors.successText, "ARTWORK")
        local unit = Theme.roundFill(row.switch.knob, 16) and Theme.cornerUnit or 1
        row.switch.knob:SetSize(16 * unit, 16 * unit)
        row.switch.knobInset = 3 * unit
        row.switch:SetPoint("LEFT")
        row.name = Theme.text(row, "body", colors.text)
        row.name:SetPoint("LEFT", 50, 0)
        row.name:SetText(L.competitionBattlegroundRules[id])
        row.name:SetWordWrap(true)
        row.unit = Theme.text(row, "meta", colors.muted)
        row.unit:SetPoint("RIGHT")
        row.unit:SetText(L.competitionPointsUnit)
        row.points = Theme.input(row, 60, 4, 30)
        row.points:SetNumeric(true)
        row.points:SetPoint("RIGHT", -26, 0)
        if row.points.SetJustifyH then
            row.points:SetJustifyH("CENTER")
        end
        row.points:SetScript("OnTextChanged", function(input, typed)
            local value = tonumber(input:GetText())
            if Theme.typed(input, typed) and value and self.rules:find(Model.battleground, id) then
                self.message = self.rules:change(Model.battleground, id, value)
                self.status:SetText(self.message and L[self.message] or "")
            end
        end)
        row.name:SetPoint("RIGHT", row.points, "LEFT", -8, 0)
        self.battlegroundRows[id] = row
    end
    self.lootChooser = Theme.actionButton(body, "secondary", L.lootRules, 200, function()
        self:chooseLoot()
    end, 30)
    self.lootChooser:SetPoint("TOPLEFT")
    self.lootChooser:SetPoint("RIGHT")
    self.creatureDropsControl = Theme.actionButton(body, "secondary", "", 200, function()
        self.creatureDrops = not self.creatureDrops
        self:refresh()
    end, 30)
    self.creatureDropsControl:SetPoint("TOPLEFT", 0, -38)
    self.creatureDropsControl:SetPoint("RIGHT")
    -- The chosen rules, so that the points can be checked without leaving.
    self.formRules = {}
    for index = 1, 12 do
        local row = CreateFrame("Frame", nil, body)
        row:SetHeight(30)
        Theme.line(row, "BOTTOM", colors.divider)
        Widget.itemIcon(row, 22, 0)
        row.points = Theme.text(row, "body", colors.goldBright)
        row.points:SetPoint("RIGHT")
        row.name = Theme.text(row, "body", colors.text)
        row.name:SetWordWrap(false)
        self.formRules[index] = row
    end
    self.formNoRules = PageParts.notice(body, "competitions", 40)
    self.discard = Theme.actionButton(body, "secondary", L.calendarDiscard, 100, function()
        self:show(self.editing and "detail" or "board")
    end, 34)
    self.publishControl = Theme.actionButton(body, "primary", L.competitionPublish, 170, function()
        self:publish()
    end, 34)
end

--- The screen where what gives points is chosen.
function View:chooseLoot()
    if self.kind == 1 then
        self:show("fishingLoot")
        return
    end
    self.lootZone = self.formZone
    self.lootZoneName = Catalog.zoneName(self.core.platform, self.lootZone)
    self.lootDirty = true
    self:show("lootRules")
end

function View:itemInfoUpdated(id)
    if self.rules:itemInfoUpdated(id) then
        self.lootDirty = true
        if self.fishingLoot then
            self.fishingLoot.dirty = true
        end
    end
end

function View:clearLootSearch()
    if self.lootSearch then
        self.lootSearch:SetText("")
    end
end

function View:selectLootItem(id)
    self:need("lootRules")
    self.lootPick = id
    local _, points = self.rules:find(self.kind, id)
    self.lootPoints:SetText(tostring(points or 1))
    self.lootDirty, self.message = true, nil
    self:refresh()
end

function View:saveLootPoints(remove)
    local id = self.lootPick
    if not id then
        return
    end
    local issue = self.rules:change(self.kind, id, tonumber(self.lootPoints:GetText()), remove)
    if issue then
        self.message = issue
    else
        if remove then
            self.lootPick = nil
        end
        self.lootDirty, self.message = true, nil
    end
    self:refresh()
end

function View:chooseRule()
    if self.kind == 3 then
        local platform = self.core.platform
        local api = platform.api
        local guid = platform:read(api.UnitGUID, "target")
        local id = type(guid) == "string"
            and tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-[%x]+$"))
        local name = platform:read(api.UnitName, "target")
        if not addon.Profile.id(id) or not addon.Profile.validText(name, 128) then
            self.message = "competitionPickCreature"
            self:refresh()
            return
        end
        self.rules.creatures[id] = name
        if not self.core.fieldData:npc(id) then
            -- The race carries only the number: the guild learns the name here.
            self.core.fieldData:write("N", { id, 0, 0, 0, name })
        end
        self:selectLootItem(id)
    elseif self.kind <= 2 then
        self.picker:open(L.pickerItem, function(query)
            return Catalog.items(self.core, query)
        end, function(row)
            self.rules.names[row.id] = row.original or row.name
            self:selectLootItem(row.id)
        end, self.lootSearch and self.lootSearch:GetText() or "", L.pickerItemsEmpty)
    end
end

function View:buildLootRules()
    local frame = panel(self.pane)
    self.lootRules, self.lootDirty = frame, true
    self:back(frame, "form")
    self.lootFilter = button(frame, L.lootOnlySelected, 154, 277, 0, function()
        self.lootOnlySelected = not self.lootOnlySelected
        self.page, self.lootDirty = 1, true
        self:refresh()
    end)
    self.lootSearch = field(frame, L.lootSearch, 0, -32, 294, 240)
    self.lootSearch:SetScript("OnTextChanged", function()
        self.page, self.lootDirty = 1, true
    end)
    self.moreLoot = button(frame, L.pickerItem, 132, 301, -51, function()
        self:chooseRule()
    end)
    self.lootScope = label(frame, 0, -77)
    self.lootRows, self.lootShown = {}, {}
    for index = 1, 5 do
        self.lootRows[index] = button(frame, "", 433, 0, -98 - (index - 1) * 24, function()
            local row = self.lootShown[index]
            if row then
                self:selectLootItem(row.id)
            end
        end)
        Widget.itemIcon(self.lootRows[index], 18, 5)
    end
    self.lootPages = self:pages(frame, -222)
    self.lootSelected = label(frame, 0, -251)
    self.lootPoints = field(frame, L.lootPoints, 0, -268, 115, 4)
    self.lootPoints:SetNumeric(true)
    self.lootSave = button(frame, L.lootApply, 124, 129, -286, function()
        self:saveLootPoints(false)
    end)
    self.lootRemove = button(frame, L.lootRemove, 121, 260, -286, function()
        self:saveLootPoints(true)
    end)
end

function View:refreshLootRules()
    local repaint = self.lootDirty or self.lootPage ~= self.page
    if self.lootDirty then
        self.lootDirty = false
        self.lootValues = self.rules:catalogue(
            self.kind,
            self.lootZone,
            self.creatureDrops,
            self.lootOnlySelected,
            Catalog.key(self.lootSearch:GetText())
        )
    end
    if repaint then
        self:layoutLootRules()
        self.lootPage = self.page
    end
    if self.rules:requestNames() then
        self.lootPage = nil
    end
end

function View:layoutLootRules()
    local rows = self.lootValues
    local offset = self:paginate(rows, #self.lootRows, self.lootPages)
    self.lootFilter:SetText(self.lootOnlySelected and L.lootAll or L.lootOnlySelected)
    self.moreLoot:SetShown(self.kind < 4)
    self.moreLoot:SetText(self.kind == 3 and L.competitionUseCreature or L.pickerItem)
    local zone = self.lootZoneName or L.pickerUnknownZone
    if self.kind == Model.battleground then
        zone = self:zoneName(self.formBattleground, Model.battleground)
    end
    local missing = self.rules:loading()
    local items = self.core.platform.api.C_Item
    local empty = self.kind <= 2 and not items and L.pickerItemsUnavailable
        or self.kind == 3 and L.competitionPickCreature
        or (missing and L.lootLoadingNames or L.lootNoResults)
    self.lootScope:SetText(#rows == 0 and empty or L.lootScope:format(Widget.display(zone)))
    for index, control in ipairs(self.lootRows) do
        local row = rows[offset + index]
        self.lootShown[index] = row
        control:SetShown(row ~= nil)
        if row then
            local item = self.kind <= 2
            Widget.setItem(control, item and row.id)
            control.label:SetJustifyH("LEFT")
            control.label:SetPoint("TOPLEFT", item and 29 or 9, 0)
            local name = Widget.display(row.name)
            local title = row.points and L.lootItemScore:format(name, row.points)
                or (row.localLoot and name or L.lootSuggestion:format(name))
            control:SetText(title)
            control:SetEnabled(row.id ~= self.lootPick)
        end
    end
    local id = self.lootPick
    self.lootSelected:SetText(id and Widget.display(self.rules:name(self.kind, id)) or "")
    self.lootPoints:SetShown(id ~= nil)
    self.lootPoints.viperiumCaption:SetShown(id ~= nil)
    self.lootSave:SetShown(id ~= nil)
    self.lootRemove:SetShown(id ~= nil and self.rules:find(self.kind, id) ~= nil)
end

-- The points panel: the button that opens the loot, then the rules chosen so
-- far with their points.
function View:refreshRules(battleground, locked, height)
    local rules = self.rules.drafts[self.kind]
    local narrow = (self.formPoints:GetWidth() or 0) < 230
    local tall = narrow and math.min(46, math.floor((height - 40) / #self.battlegroundRows)) or 46
    for id, row in ipairs(self.battlegroundRows) do
        row:SetShown(battleground and not locked)
        local _, points = self.rules:find(Model.battleground, id)
        Theme.setOutline(row.switch.edges, points and colors.success or colors.wellEdge)
        row.switch.fill:SetColorTexture(unpack(points and Theme.chipStyles.green[1] or colors.well))
        row.switch.knob:ClearAllPoints()
        row.switch.knob:SetPoint(points and "RIGHT" or "LEFT", (points and -1 or 1) * row.switch.knobInset, 0)
        row.switch.knob:SetColorTexture(unpack(points and colors.successText or colors.placeholder))
        row.name:SetTextColor(unpack(points and colors.text or colors.muted))
        -- A narrow column puts the name over its switch and points.
        row:SetHeight(tall)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -(id - 1) * tall)
        row:SetPoint("TOPRIGHT", 0, -(id - 1) * tall)
        row.name:ClearAllPoints()
        row.switch:ClearAllPoints()
        row.points:ClearAllPoints()
        row.unit:ClearAllPoints()
        if narrow then
            row.name:SetPoint("TOPLEFT", 0, -3)
            row.name:SetPoint("TOPRIGHT", 0, -3)
            row.switch:SetPoint("BOTTOMLEFT", 0, 5)
            row.points:SetPoint("BOTTOMRIGHT", -26, 4)
            row.unit:SetPoint("BOTTOMRIGHT", 0, 9)
        else
            row.name:SetPoint("LEFT", 50, 0)
            row.name:SetPoint("RIGHT", row.points, "LEFT", -8, 0)
            row.switch:SetPoint("LEFT")
            row.points:SetPoint("RIGHT", -26, 0)
            row.unit:SetPoint("RIGHT")
        end
        row.points:SetHeight(narrow and 22 or 30)
        row.name:SetWordWrap(not narrow)
        if points and not (row.points.HasFocus and row.points:HasFocus()) then
            Theme.setText(row.points, tostring(points))
        end
    end
    local loot = not battleground and not locked
    self.lootChooser:SetShown(loot)
    Theme.setText(
        self.formPoints.count,
        loot and #rules > 0 and ("%d / %d"):format(#rules, Model.maximumRules) or ""
    )
    local drops = self.kind == 2 and loot
    self.creatureDropsControl:SetShown(drops)
    self.creatureDropsControl:SetText(self.creatureDrops and L.competitionDropsOn or L.competitionDropsOff)
    local listed = not battleground or locked
    local top = (loot and 38 or 0) + (drops and 38 or 0)
    local footer = self.formFooter or 42
    local room = math.floor((height - top - footer) / 30)
    local size = math.max(0, math.min(#self.formRules, room))
    -- The last line says how many do not fit.
    local shown = #rules > size and size - 1 or #rules
    for index, row in ipairs(self.formRules) do
        local rule = listed and index <= shown and rules[index] or nil
        local more = listed and not rule and index == shown + 1 and index <= size and #rules > shown
        row:SetShown(rule ~= nil or more)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -top - (index - 1) * 30)
        row:SetPoint("TOPRIGHT", 0, -top - (index - 1) * 30)
        local item = rule and self.kind <= 2
        Widget.setItem(row, item and rule.id)
        row.name:ClearAllPoints()
        row.name:SetPoint("LEFT", item and 30 or 0, 0)
        row.name:SetPoint("RIGHT", row.points, "LEFT", -8, 0)
        if rule then
            Theme.setText(row.points, addon.ScaglieUI.points(rule.points))
            Theme.fitText(row.name, Widget.display(self.rules:name(self.kind, rule.id, index)), "body")
        elseif more then
            Theme.setText(row.points, "")
            Theme.fitText(row.name, L.competitionMoreRules:format(#rules - shown), "body")
        end
        row.name:SetTextColor(unpack(rule and colors.text or colors.muted))
    end
    self.formNoRules:SetPoint("TOPLEFT", 0, -top)
    self.formNoRules:SetPoint("BOTTOMRIGHT", 0, footer)
    self.formNoRules:say(loot and #rules == 0 and L.competitionNoRules or nil, L.competitionNoRulesHint)
end
