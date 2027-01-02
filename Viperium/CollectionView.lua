local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
local View = {}
View.__index = View
addon.CollectionView = View

-- Scoperte › Oggetti speciali: the rewards worth having besides experience and
-- equipment (SpecialQuestData), in two columns under the name of their kind,
-- those to get first. A click
-- opens the page of one, with how to get it, one quest after the other.
local rowHeight, columnGap, iconSize = 66, 36, 40
local headHeight, kindHeight, twoColumns = 44, 32, 700
local sideWidth, slotSize = 280, 52

local function inCombat(platform)
    return platform:read(platform.api.InCombatLockdown) == true
end

local function listRow(parent, onClick)
    local row = Theme.tableRow(parent, onClick)
    row:SetHeight(rowHeight)
    addon.Widgets.itemIcon(row, iconSize, 6, true)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 58, -9)
    row.name:SetWordWrap(false)
    row.meta = Theme.text(row, "meta", colors.muted)
    row.meta:SetPoint("TOPLEFT", 58, -29)
    row.meta:SetWordWrap(true)
    if row.meta.SetMaxLines then
        row.meta:SetMaxLines(2)
    end
    row.place = Theme.text(row, "meta", colors.secondary)
    row.place:SetPoint("TOPRIGHT", -8, -10)
    row.place:SetJustifyH("RIGHT")
    row.place:SetWordWrap(false)
    row.level = Theme.text(row, "meta", colors.muted)
    row.level:SetPoint("TOPRIGHT", -8, -29)
    row.level:SetJustifyH("RIGHT")
    row.level:SetWordWrap(false)
    return row
end

function View.new(core, frame, heading)
    local sizes = Theme.sizes
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -sizes.padX, 18)
    local self = setmetatable({
        core = core,
        pane = pane,
        filter = "todo",
        listRows = {},
        kindRows = {},
        requested = {},
        tracked = {},
    }, View)
    local list = CreateFrame("Frame", nil, pane)
    list:SetAllPoints()
    self.list = list
    self.title = Theme.text(list, "bar", colors.goldTitle)
    self.title:SetPoint("TOPLEFT", 0, -6)
    self.title:SetText(L.navigationTabs.collection)
    self.count = Theme.text(list, "body", colors.muted)
    self.count:SetPoint("LEFT", self.title, "RIGHT", 12, -1)
    self.filters = Theme.segmentedBar(list, 32, function(key)
        self:choose(key)
    end)
    self.filters:SetPoint("TOPRIGHT")
    self.filters:set({
        { "todo", L.specialFilters.todo },
        { "done", L.specialFilters.done },
        { "all", L.specialFilters.all },
    })
    self.scroll = addon.Widgets.scrollFrame(list)
    self.scroll:SetPoint("TOPLEFT", 0, -headHeight)
    self.empty = Theme.text(self.scroll.content, "body", colors.secondary)
    self.empty:SetPoint("TOPLEFT", 0, -8)
    self.empty:SetText(L.specialNone)

    local detail = addon.Widgets.scrollFrame(pane)
    self.detail, self.body = detail, detail.content
    local body = self.body
    self.slot = Theme.itemSlot(body, slotSize)
    self.slot:SetPoint("TOPLEFT")
    self.name = Theme.text(body, "page", colors.goldTitle)
    self.name:SetPoint("TOPLEFT", slotSize + 14, 0)
    self.name:SetWordWrap(false)
    self.chip = Theme.chip(body, "gold", "")
    self.chip:SetPoint("TOPLEFT", slotSize + 14, -32)
    self.status = Theme.text(body, "meta", colors.goldBright)
    self.status:SetPoint("LEFT", self.chip, "RIGHT", 10, 0)
    self.benefit = Theme.text(body, "body", colors.text)
    self.benefit:SetWordWrap(true)
    self.path = Theme.text(body, "bar", colors.goldTitle)
    self.path:SetText(L.specialHow)
    self.steps = addon.StepList.new(body)
    self.facts = Theme.text(body, "body", colors.secondary)
    self.facts:SetWordWrap(true)
    self.facts:SetSpacing(6)
    self.factsTitle = Theme.text(body, "panel", colors.goldTitle)
    self.factsTitle:SetText(L.specialBefore)

    self.message = Theme.text(pane, "body", colors.secondary)
    self.message:SetPoint("TOPLEFT")
    self.message:SetText(L.specialEmpty)
    pane:SetScript("OnSizeChanged", function()
        if pane:IsVisible() then
            self:refresh(true)
        end
    end)
    return self
end

-- The item's name, asked to the client once when it is not there yet.
function View:itemName(row)
    local platform, item = self.core.platform, row.special.item
    local name = addon.NameCatalog.itemName(platform, item)
    if not name and not self.requested[item] then
        self.requested[item] = true
        platform:read(platform.api.C_Item and platform.api.C_Item.RequestLoadItemDataByID, item)
    end
    return name and addon.Widgets.display(name) or L.activityLootItemLoading
end

local function piecesName(platform, pieces)
    return addon.Widgets.display(addon.NameCatalog.itemName(platform, pieces.item) or pieces.name)
end

local function piecesHeld(row)
    return L.specialPiecesHeld:format(row.held, row.special.pieces.count)
end

local function shows(self, row)
    return self.filter == "all" or (row.state == "done") == (self.filter == "done")
end

--- The rewards of the filter by kind: the kinds in order, and the rows of each.
--- The one with the first to get is on top.
function View:listed(rows)
    local kinds, byKind = {}, {}
    for _, row in ipairs(rows) do
        if shows(self, row) then
            local kind = row.special.kind
            if not byKind[kind] then
                byKind[kind] = {}
                kinds[#kinds + 1] = kind
            end
            table.insert(byKind[kind], row)
        end
    end
    return kinds, byKind
end

function View.zoneOf(platform, row)
    local zone = row.map and addon.NameCatalog.zoneName(platform, row.map)
    return zone and addon.Widgets.display(zone)
end

--- Where the character stands with it, when it has begun or has it.
function View.statusText(row)
    if row.state == "done" then
        return L.specialDone
    elseif row.state == "later" then
        return L.specialFromLevel:format(row.special.minimum)
    end
    return row.held and piecesHeld(row)
        or row.ready and L.rewardQuestEvidence.turnIn
        or row.active and L.rewardQuestEvidence.active
        or ""
end

-- The title of a kind over its rewards.
function View:drawKind(index, kind, y, width)
    local title = self.kindRows[index]
    if not title then
        title = CreateFrame("Frame", nil, self.scroll.content)
        title:SetHeight(kindHeight)
        title.name = Theme.text(title, "panel", colors.goldTitle)
        title.name:SetPoint("BOTTOMLEFT", 0, 7)
        Theme.line(title, "BOTTOM", colors.divider)
        self.kindRows[index] = title
    end
    title:ClearAllPoints()
    title:SetPoint("TOPLEFT", 0, -y)
    title:SetWidth(width)
    Theme.setText(title.name, L.specialKindNames[kind])
    title:Show()
end

function View:drawEntry(index, entry, x, y, wide)
    local platform = self.core.platform
    local row = self.listRows[index]
    if not row then
        row = listRow(self.scroll.content, function(control)
            self:select(control.key)
        end)
        self.listRows[index] = row
    end
    row.key, row.entry = entry.special.key, entry
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", x, -y)
    row:SetWidth(wide)
    row:Show()
    addon.Widgets.setItem(row, entry.special.item)
    local later = entry.state == "later"
    row.itemIcon:SetAlpha(later and 0.6 or 1)
    row.name:SetTextColor(unpack(later and colors.secondary or colors.text))
    Theme.setText(row.name, self:itemName(entry))
    local status = View.statusText(entry)
    local begun = entry.state == "now" and status ~= ""
    Theme.setText(row.place, begun and status or View.zoneOf(platform, entry) or "")
    row.place:SetTextColor(unpack(begun and colors.goldBright or colors.secondary))
    Theme.setText(
        row.level,
        entry.state == "done" and status
            or L.specialFromLevel:format(entry.special.minimum or entry.special.level)
    )
    row.level:SetTextColor(unpack(entry.state == "done" and colors.successText or colors.muted))
    local taken = math.min(
        math.floor(wide * 0.45),
        math.ceil(math.max(Theme.textWidth(row.place, 6), Theme.textWidth(row.level, 6))) + 2
    )
    row.place:SetWidth(math.max(1, taken))
    row.level:SetWidth(math.max(1, taken))
    row.name:SetWidth(math.max(1, wide - 58 - taken - 20))
    row.meta:SetWidth(math.max(1, wide - 58 - taken - 20))
    local benefit = addon.HomeAdvice.specialBenefit(entry) or ""
    local function write(lines)
        if row.meta.SetMaxLines then
            row.meta:SetMaxLines(lines)
        end
        row.meta.fit = nil
        return Theme.fitText(row.meta, benefit, "meta")
    end
    -- The smallest letters have room for a third line.
    if write(2) == "label" and row.meta.IsTruncated and row.meta:IsTruncated() then
        write(3)
        Theme.font(row.meta, "label")
    end
end

function View:drawList(rows)
    local width = math.max(1, math.floor(self.scroll:GetWidth() or 0))
    local kinds, byKind = self:listed(rows)
    self.filters:select(self.filter)
    local columns = width >= twoColumns and 2 or 1
    local wide = math.floor((width - (columns - 1) * columnGap) / columns)
    local used, y = 0, 0
    for index, kind in ipairs(kinds) do
        self:drawKind(index, kind, y, width)
        y = y + kindHeight
        for place, entry in ipairs(byKind[kind]) do
            used = used + 1
            local column, line = (place - 1) % columns, math.floor((place - 1) / columns)
            self:drawEntry(used, entry, column * (wide + columnGap), y + line * rowHeight, wide)
        end
        y = y + math.ceil(#byKind[kind] / columns) * rowHeight + 8
    end
    for index = #kinds + 1, #self.kindRows do
        self.kindRows[index]:Hide()
    end
    for index = used + 1, #self.listRows do
        self.listRows[index].entry = nil
        self.listRows[index]:Hide()
    end
    self.empty:SetShown(used == 0)
    self.scroll.content:SetWidth(width)
    addon.Widgets.fitScroll(self.scroll, math.max(30, y))
end

-- What to know before leaving: level, group, place and starter.
local function facts(platform, row)
    local parts = {}
    if row.state == "now" and not row.suited then
        parts[#parts + 1] = L.specialLevel:format(row.special.level)
    end
    if row.special.group and not row.held then
        parts[#parts + 1] = L.specialGroup
    end
    local zone = View.zoneOf(platform, row)
    if zone then
        parts[#parts + 1] = L.specialFacts.zone
            .. ": "
            .. (row.x and L.worldEventPlace:format(zone, row.x, row.y) or zone)
    end
    if row.npc then
        parts[#parts + 1] = (row.ready and L.specialFacts.turnIn or L.specialFacts.npc)
            .. ": "
            .. addon.Widgets.display(addon.GameNames.npc(row.npc))
    end
    return table.concat(parts, "\n")
end

local function stageOf(row)
    return row.ready and "ready" or row.active and "active" or "offer"
end

-- What the map and the arrow say of the quest to do now.
local function questWords(platform, row)
    return addon.QuestLead.words(platform, row.id, stageOf(row), row, row.name)
end

-- The quests in order and, after them, the pieces to put together.
function View:stepsOf(row, buttons)
    local texts, entry = L.specialQuests[row.special.key], row.special
    local pieces, steps = entry.pieces, {}
    for index = 1, #entry.steps + (pieces and 1 or 0) do
        local step, current = entry.steps[index], index == row.step
        local done = row.state == "done"
            or row.finished and row.finished[index] == true
            or not entry.free and row.step ~= nil and index < row.step
        -- A finished quest keeps its line only: what to do there is over.
        local hint = not done and (texts[index] or current and texts.continue) or nil
        if not step and not done then
            hint = row.held and row.held >= pieces.count and L.specialPiecesReady or texts.pieces
        end
        steps[index] = {
            title = step and addon.Widgets.display(
                current and row.name or addon.GameNames.quest(step[1], step[2])
            ) or L.specialPieces:format(pieces.count, piecesName(self.core.platform, pieces)),
            meta = hint,
            state = done and "done" or current and "current" or "todo",
            note = current
                    and not done
                    and step
                    and row.state == "now"
                    and L.dungeonQuestStates[stageOf(row)]
                or nil,
            buttons = current and not done and buttons or nil,
        }
    end
    return steps
end

-- What the page offers to do now: the arrow to the place and the map.
function View:actionsOf(row)
    local platform = self.core.platform
    local map = row.map ~= nil and addon.Navigation.canOpenMap(platform)
    if row.state == "done" or not (row.active or map) then
        return nil
    end
    local fighting, tracked = inCombat(platform), self:isTracked(row)
    return {
        {
            tracked and L.experienceTracked or L.experienceTrack,
            function()
                self:track(row)
            end,
            disabled = fighting or tracked,
        },
        {
            row.active and not map and L.activityOpenQuest or L.questLeadMap[stageOf(row)],
            function()
                self:openPlace(row)
            end,
            disabled = fighting,
        },
    }
end

--- Without its head, which is then of the page of the joystick (PadGallery.lua).
function View:bare(on)
    if self.bared ~= on then
        self.bared = on
        if self.current then
            self:drawDetail(self.current)
        end
    end
end

function View:drawDetail(row)
    local width = math.max(1, math.floor(self.detail:GetWidth() or 0))
    local todo, left = row.state ~= "done", slotSize + 14
    local color = Theme.setItemSlot(self.slot, row.special.item)
    Theme.setText(self.name, self:itemName(row))
    self.name:SetTextColor(unpack(color))
    self.name:SetWidth(math.max(1, width - left))
    Theme.setChip(self.chip, "gold", L.specialKinds[row.special.kind])
    Theme.setText(self.status, View.statusText(row))
    self.status:SetTextColor(unpack(todo and colors.goldBright or colors.successText))
    for _, region in ipairs({ self.name, self.chip, self.status }) do
        region:SetShown(not self.bared)
    end
    local y = slotSize + 14
    self.benefit:ClearAllPoints()
    if self.bared then
        self.benefit:SetPoint("LEFT", self.slot, "RIGHT", 14, 0)
    else
        self.benefit:SetPoint("TOPLEFT", 0, -y)
    end
    self.benefit:SetWidth(self.bared and math.max(1, width - left) or width)
    Theme.setText(self.benefit, addon.HomeAdvice.specialBenefit(row) or "")
    local height = not self.bared
            and self.benefit:GetText() ~= ""
            and math.ceil(self.benefit:GetStringHeight() or 16) + 18
        or 0
    y = y + height
    local info = todo and facts(self.core.platform, row) or ""
    local across = info ~= "" and width >= twoColumns
    local main = across and width - sideWidth - columnGap or width
    self.path:ClearAllPoints()
    self.path:SetPoint("TOPLEFT", 0, -y)
    self.actions = self:actionsOf(row)
    local buttons = self.actions
    if self.bared and buttons then
        -- With the joystick the first one is the golden button of the page.
        buttons = { buttons[2] }
        buttons[1].quiet = true
    end
    local steps = self:stepsOf(row, buttons)
    local bottom = self.steps:draw(steps, main, 0, y + 30, todo and row.step or #steps + 1)
    self.factsTitle:SetShown(info ~= "")
    self.facts:SetShown(info ~= "")
    Theme.setText(self.facts, info)
    if info ~= "" then
        local x, top = across and main + columnGap or 0, across and y + 4 or bottom + 18
        self.factsTitle:ClearAllPoints()
        self.factsTitle:SetPoint("TOPLEFT", x, -top)
        self.facts:ClearAllPoints()
        self.facts:SetPoint("TOPLEFT", x, -top - 26)
        self.facts:SetWidth(across and sideWidth or width)
        bottom = math.max(bottom, top + 26 + math.ceil(self.facts:GetStringHeight() or 16))
    end
    self.body:SetWidth(width)
    addon.Widgets.fitScroll(self.detail, bottom)
end

-- A place counts as tracked while the last waypoint placed from here is still
-- the right one: the same quest leads elsewhere once taken or finished. A
-- quest in progress without a place follows the client.
local function stop(row)
    return ("%d:%s:%s"):format(row.id, tostring(row.active), tostring(row.ready))
end

function View:isTracked(row)
    if row.active and not row.map then
        return addon.Navigation.isTracked(self.core.platform, row.id)
    end
    return row.id ~= nil and self.tracked[stop(row)] == true
end

function View:track(row)
    row = row or self.current
    if not row or not row.id then
        return
    end
    if inCombat(self.core.platform) then
        addon.Widgets.printLine(L.experienceTrackCombat)
        return
    end
    addon.SpecialQuests.update(self.core.platform, row)
    local label, detail = questWords(self.core.platform, row)
    local done = addon.Navigation.track(self.core, {
        quest = row.active and row.id or nil,
        map = row.map,
        x = row.x,
        y = row.y,
        label = label,
        detail = detail,
    })
    if done.waypoint == "placed" then
        self.tracked[stop(row)] = true
    elseif row.active and not done.map then
        done.map = addon.Navigation.openQuest(self.core.platform, row.id)
    end
    if row.active and not row.map then
        addon.Navigation.explainQuest(self.core.platform, row.id)
    end
    local followed = done.watched or done.waypoint or done.map
    addon.Widgets.printLine(
        (followed and L.experienceTrackDone or L.experienceTrackFailed):format(
            addon.Widgets.display(row.name)
        )
    )
    self:refresh(true)
end

-- The map where the quest leads now, else its page in the journal.
function View:openPlace(row)
    local platform = self.core.platform
    row = row or self.current
    if not row or not row.id then
        return
    end
    addon.SpecialQuests.update(platform, row)
    if row.map then
        local label, detail = questWords(platform, row)
        addon.WorldMap.open(platform, row.map, row.x, row.y, label or row.npc, nil, detail)
    elseif row.active then
        addon.Navigation.explainQuest(platform, row.id)
        addon.Navigation.openQuest(platform, row.id)
    end
end

--- Filters the list: to get, obtained or all.
function View:choose(filter)
    self.filter = filter
    self.scroll:SetVerticalScroll(0)
    self:refresh(true)
end

--- Opens the page of one reward, or the list without a key.
function View:select(key)
    if self.selected ~= key then
        self.selected = key
        self.detail:SetVerticalScroll(0)
    end
    self:refresh(true)
    if self.onTab then
        self.onTab()
    end
end

--- The path in the bar: the list, then the reward with the others.
function View:shellPath()
    if not self.current then
        return nil
    end
    return {
        {
            text = L.navigationTabs.collection,
            open = function()
                self:select(nil)
            end,
        },
        {
            text = self:itemName(self.current),
            menu = function()
                local rows = {}
                for _, row in ipairs(self.rows or {}) do
                    if row == self.current or shows(self, row) then
                        rows[#rows + 1] = {
                            text = self:itemName(row),
                            info = L.specialKinds[row.special.kind],
                            selected = row == self.current,
                            open = function()
                                self:select(row.special.key)
                            end,
                        }
                    end
                end
                return rows
            end,
        },
    }
end

--- Opens the page on a suggestion of the Home, or on the list.
function View:showRecommendation(row)
    self:select(type(row) == "table" and row.special and row.special.key or nil)
end

--- An item name arrived: only the lines that show it change.
function View:itemInfoUpdated(item)
    if not self.requested[item] then
        return
    end
    self.requested[item] = nil
    for _, row in ipairs(self.listRows) do
        if row.entry and row.entry.special.item == item then
            Theme.setText(row.name, self:itemName(row.entry))
            addon.Widgets.setItem(row, item)
        end
    end
    local current = self.current
    if current and current.special.item == item then
        Theme.setText(self.name, self:itemName(current))
        self.name:SetTextColor(unpack(Theme.setItemSlot(self.slot, item)))
    end
end

function View:refresh(force)
    local core = self.core
    if self.owner ~= core.character then
        self.owner, self.selected, self.current, self.tracked = core.character, nil, nil, {}
        force = true
    end
    local snapshot = core.activities and core.activities:snapshot()
    local rows = snapshot and snapshot.collection or {}
    local tracked = self.current and self:isTracked(self.current)
    local fighting = inCombat(core.platform)
    if not force and self.rows == rows and self.wasTracked == tracked and self.fighting == fighting then
        return
    end
    self.rows, self.fighting = rows, fighting
    self.message:SetShown(#rows == 0)
    local chosen, total, obtained = nil, 0, 0
    for _, row in ipairs(rows) do
        if row.special.key == self.selected then
            chosen = row
        end
        -- Bags come and go: the count is of what stays in the collection.
        if row.special.kind ~= "bag" then
            total = total + 1
            obtained = obtained + (row.state == "done" and 1 or 0)
        end
    end
    self.current = chosen
    self.wasTracked = chosen and self:isTracked(chosen)
    self.list:SetShown(#rows > 0 and not chosen)
    self.detail:SetShown(chosen ~= nil)
    if chosen then
        self:drawDetail(chosen)
    elseif #rows > 0 then
        Theme.setText(self.count, total > 0 and L.specialObtained:format(obtained, total) or "")
        self:drawList(rows)
    end
end
