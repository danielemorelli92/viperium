local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
local View = {}
View.__index = View
addon.CollectionView = View

-- Curiosità & Mondo › Collezione: the rewards worth having besides experience and
-- equipment (SpecialQuestData). On the left what the character can get now,
-- what waits for a later level and what is already obtained; on the right
-- how to get the chosen reward, one quest after the other.
local rowHeight, sectionHeight, iconSize = 50, 26, 34
local narrowestList, widestList = 200, 320
local groups = { "now", "later", "done" }

local function inCombat(platform)
    return platform:read(platform.api.InCombatLockdown) == true
end

local function listRow(parent, onClick)
    local row = Theme.tableRow(parent, onClick)
    row:SetHeight(rowHeight)
    addon.Widgets.itemIcon(row, iconSize, 8)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 52, -8)
    row.name:SetPoint("RIGHT", -10, 0)
    row.name:SetWordWrap(false)
    row.meta = Theme.text(row, "meta", colors.muted)
    row.meta:SetPoint("TOPLEFT", 52, -26)
    row.meta:SetPoint("RIGHT", -10, 0)
    row.meta:SetWordWrap(false)
    return row
end

-- One quest of the path: its number, its name and what to do. The one to do
-- now has the gold frame.
local function stepRow(parent)
    local row = Theme.plate(parent)
    row.number = Theme.text(row, "body", colors.goldBright)
    row.number:SetPoint("TOPLEFT", 12, -10)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 36, -10)
    row.name:SetPoint("RIGHT", -70, 0)
    row.name:SetWordWrap(false)
    row.state = Theme.text(row, "meta", colors.successText)
    row.state:SetPoint("TOPRIGHT", -12, -11)
    row.hint = Theme.text(row, "meta", colors.secondary)
    row.hint:SetPoint("TOPLEFT", 36, -30)
    row.hint:SetWordWrap(true)
    row.hint:SetSpacing(3)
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
        listRows = {},
        steps = {},
        strips = {},
        requested = {},
        tracked = {},
    }, View)
    local list, content = Theme.scrollPanel(pane, L.collection)
    list:SetPoint("TOPLEFT")
    list:SetPoint("BOTTOMLEFT")
    list:SetWidth(widestList)
    Theme.styleScrollBar(list.scroll)
    self.list, self.listContent = list, content
    for _, state in ipairs(groups) do
        self.strips[state] = Theme.section(content, L.specialStates[state])
    end
    local detail, body = Theme.scrollPanel(pane, "")
    detail:SetPoint("TOPLEFT", list, "TOPRIGHT", sizes.gap, 0)
    detail:SetPoint("BOTTOMRIGHT")
    detail.title:SetPoint("RIGHT", -sizes.panelPadding, 0)
    detail.title:SetWordWrap(false)
    Theme.styleScrollBar(detail.scroll)
    self.detail, self.body = detail, body
    self.slot = Theme.itemSlot(body, 44)
    self.slot:SetPoint("TOPLEFT")
    self.chip = Theme.chip(body, "gold", "")
    self.chip:SetPoint("TOPLEFT", 56, 0)
    self.status = Theme.text(body, "meta", colors.goldBright)
    self.status:SetPoint("LEFT", self.chip, "RIGHT", 10, 0)
    self.benefit = Theme.text(body, "body", colors.text)
    self.benefit:SetPoint("TOPLEFT", 56, -26)
    self.benefit:SetWordWrap(true)
    self.facts = Theme.text(body, "meta", colors.secondary)
    self.facts:SetWordWrap(true)
    self.path = Theme.section(body, L.specialHow)
    self.trackQuest = Theme.actionButton(detail.body, "primary", L.experienceTrack, 150, function()
        self:track()
    end, sizes.compactButton)
    self.trackQuest:SetPoint("BOTTOMLEFT")
    self.trackQuest:SetPoint("RIGHT", detail.body, "CENTER", -4, 0)
    self.place = Theme.actionButton(detail.body, "secondary", L.activityOpenMap, 150, function()
        self:openPlace()
    end, sizes.compactButton)
    self.place:SetPoint("BOTTOMRIGHT")
    self.place:SetPoint("LEFT", detail.body, "CENTER", 4, 0)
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

local function listMeta(row)
    local kind = L.specialKinds[row.special.kind]
    if row.state == "done" then
        return kind
    elseif row.state == "later" then
        return L.signalListRow:format(kind, L.specialFromLevel:format(row.special.minimum))
    elseif row.held then
        return L.signalListRow:format(kind, piecesHeld(row))
    end
    return L.signalListRow:format(kind, addon.HomeAdvice.specialBenefit(row))
end

function View:drawList(rows, width)
    local y, used, counts = 0, 0, { now = 0, later = 0, done = 0 }
    for _, row in ipairs(rows) do
        counts[row.state] = counts[row.state] + 1
    end
    for _, state in ipairs(groups) do
        local strip = self.strips[state]
        strip:SetShown(counts[state] > 0)
        if counts[state] > 0 then
            strip:ClearAllPoints()
            strip:SetPoint("TOPLEFT", 0, -y)
            strip:SetWidth(width)
            Theme.setText(strip.meta, tostring(counts[state]))
            y = y + sectionHeight
        end
        for _, entry in ipairs(rows) do
            if entry.state == state then
                used = used + 1
                local row = self.listRows[used]
                if not row then
                    row = listRow(self.listContent, function(control)
                        self:select(control.key)
                    end)
                    self.listRows[used] = row
                end
                row.key, row.entry = entry.special.key, entry
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -y)
                row:SetWidth(width)
                row:Show()
                y = y + rowHeight
                Theme.markRow(row, row.key == self.selected)
                addon.Widgets.setItem(row, entry.special.item)
                row.itemIcon:SetAlpha(state == "later" and 0.6 or 1)
                row.name:SetTextColor(unpack(state == "later" and colors.secondary or colors.text))
                Theme.setText(row.name, self:itemName(entry))
                Theme.setText(row.meta, listMeta(entry))
            end
        end
    end
    for index = used + 1, #self.listRows do
        self.listRows[index].entry = nil
        self.listRows[index]:Hide()
    end
    self.listContent:SetSize(width, math.max(1, y))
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
    local zone = row.map and addon.NameCatalog.zoneName(platform, row.map)
    if zone then
        zone = addon.Widgets.display(zone)
        parts[#parts + 1] = L.specialFacts.zone
            .. ": "
            .. (row.x and L.worldEventPlace:format(zone, row.x, row.y) or zone)
    end
    if row.npc then
        parts[#parts + 1] = (row.ready and L.specialFacts.turnIn or L.specialFacts.npc)
            .. ": "
            .. addon.Widgets.display(addon.GameNames.npc(row.npc))
    end
    return table.concat(parts, " · ")
end

function View:drawSteps(row, width, y)
    local texts, entry = L.specialQuests[row.special.key], row.special
    local pieces = entry.pieces
    local count = #entry.steps + (pieces and 1 or 0)
    for index = 1, count do
        -- After the quests, the pieces to put together.
        local step = entry.steps[index]
        local card = self.steps[index]
        if not card then
            card = stepRow(self.body)
            self.steps[index] = card
        end
        local current = index == row.step
        local done = row.state == "done"
            or row.finished and row.finished[index] == true
            or not entry.free and index < row.step
        Theme.setOutline(card.edges, current and colors.gold or colors.panelEdge)
        Theme.setText(card.number, tostring(index))
        Theme.setText(
            card.name,
            step and addon.Widgets.display(current and row.name or addon.GameNames.quest(step[1], step[2]))
                or L.specialPieces:format(pieces.count, piecesName(self.core.platform, pieces))
        )
        Theme.setText(card.state, step and L.specialStepDone or L.specialPiecesDone)
        card.name:SetTextColor(unpack(done and colors.muted or colors.text))
        card.state:SetShown(done == true)
        card.name:SetPoint("RIGHT", done and -70 or -10, 0)
        -- A finished quest keeps its line only: what to do there is over.
        local hint = not done and (texts[index] or current and texts.continue) or nil
        if not step and not done then
            hint = row.held and row.held >= pieces.count and L.specialPiecesReady or texts.pieces
        end
        card.hint:SetShown(hint ~= nil)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", 0, -y)
        card:SetWidth(width)
        local height = 34
        if hint then
            card.hint:SetWidth(math.max(1, width - 48))
            Theme.setText(card.hint, hint)
            height = 30 + math.max(12, card.hint:GetStringHeight() or 0) + 12
        end
        card:SetHeight(height)
        card:Show()
        y = y + height + 6
    end
    for index = count + 1, #self.steps do
        self.steps[index]:Hide()
    end
    return y
end

local statusText = {
    now = function(row)
        return row.held and piecesHeld(row)
            or row.ready and L.rewardQuestEvidence.turnIn
            or row.active and L.rewardQuestEvidence.active
            or ""
    end,
    later = function(row)
        return L.specialFromLevel:format(row.special.minimum)
    end,
    done = function()
        return L.specialDone
    end,
}

function View:drawDetail(row, width)
    local platform, todo = self.core.platform, row.state ~= "done"
    local color = Theme.setItemSlot(self.slot, row.special.item)
    Theme.setText(self.detail.title, self:itemName(row))
    self.detail.title:SetTextColor(unpack(color))
    Theme.setChip(self.chip, "gold", L.specialKinds[row.special.kind])
    Theme.setText(self.status, statusText[row.state](row))
    self.status:SetTextColor(unpack(row.state == "done" and colors.successText or colors.goldBright))
    -- A narrow detail puts the state under the chip instead of beside it.
    local below = 56 + self.chip:GetWidth() + 10 + Theme.textWidth(self.status, 7) > width
    self.status:ClearAllPoints()
    if below then
        self.status:SetPoint("TOPLEFT", 56, -24)
    else
        self.status:SetPoint("LEFT", self.chip, "RIGHT", 10, 0)
    end
    local top = below and 44 or 26
    self.benefit:SetPoint("TOPLEFT", 56, -top)
    self.benefit:SetWidth(math.max(1, width - 56))
    Theme.setText(self.benefit, addon.HomeAdvice.specialBenefit(row))
    local y = math.max(44, top + (self.benefit:GetStringHeight() or 14)) + 10
    local info = todo and facts(platform, row) or ""
    self.facts:SetShown(info ~= "")
    if info ~= "" then
        self.facts:ClearAllPoints()
        self.facts:SetPoint("TOPLEFT", 0, -y)
        self.facts:SetWidth(width)
        Theme.setText(self.facts, info)
        y = y + (self.facts:GetStringHeight() or 12) + 10
    end
    self.path:ClearAllPoints()
    self.path:SetPoint("TOPLEFT", 0, -y)
    self.path:SetWidth(width)
    y = self:drawSteps(row, width, y + sectionHeight + 8)
    self.body:SetSize(width, math.max(1, y))
    local map = todo and row.map ~= nil and addon.Navigation.canOpenMap(platform)
    local actions = todo and (row.active or map) == true
    local fighting, tracked = inCombat(platform), self:isTracked(row)
    local sizes = Theme.sizes
    self.detail.scroll:SetPoint("BOTTOMRIGHT", -20, actions and sizes.compactButton + sizes.panelPadding or 0)
    self.trackQuest:SetShown(actions)
    self.trackQuest:SetEnabled(not fighting and not tracked)
    Theme.setText(self.trackQuest, tracked and L.experienceTracked or L.experienceTrack)
    self.place:SetShown(actions)
    self.place:SetEnabled(not fighting)
    Theme.setText(self.place, row.active and not map and L.activityOpenQuest or L.activityOpenMap)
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

function View:track()
    local row = self.current
    if not row or not row.id then
        return
    end
    if inCombat(self.core.platform) then
        addon.Widgets.printLine(L.experienceTrackCombat)
        return
    end
    addon.SpecialQuests.update(self.core.platform, row)
    local done = addon.Navigation.track(self.core, {
        quest = row.active and row.id or nil,
        map = row.map,
        x = row.x,
        y = row.y,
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
function View:openPlace()
    local row, platform = self.current, self.core.platform
    if not row or not row.id then
        return
    end
    addon.SpecialQuests.update(platform, row)
    if row.map then
        addon.WorldMap.open(platform, row.map, row.x, row.y, row.npc)
    elseif row.active then
        addon.Navigation.explainQuest(platform, row.id)
        addon.Navigation.openQuest(platform, row.id)
    end
end

function View:select(key)
    if self.selected ~= key then
        self.selected = key
        self.detail.scroll:SetVerticalScroll(0)
    end
    self:refresh(true)
end

--- Opens the page on a suggestion of the Home.
function View:showRecommendation(row)
    if type(row) == "table" and row.special then
        self:select(row.special.key)
    end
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
        Theme.setText(self.detail.title, self:itemName(current))
        self.detail.title:SetTextColor(unpack(Theme.setItemSlot(self.slot, item)))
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
    self.list:SetShown(#rows > 0)
    self.detail:SetShown(#rows > 0)
    self.message:SetShown(#rows == 0)
    if #rows == 0 then
        self.current = nil
        return
    end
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
    chosen = chosen or rows[1]
    self.selected, self.current = chosen.special.key, chosen
    self.wasTracked = self:isTracked(chosen)
    local whole = self.pane:GetWidth() or 0
    self.list:SetWidth(math.max(narrowestList, math.min(widestList, math.floor(whole * 0.38))))
    Theme.setText(self.list.count, total > 0 and L.specialObtained:format(obtained, total) or "")
    self:drawList(rows, math.max(1, math.floor(self.list.scroll:GetWidth() or 0)))
    self:drawDetail(chosen, math.max(1, math.floor(self.detail.scroll:GetWidth() or 0)))
end
