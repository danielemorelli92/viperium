local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, Quests, display = Theme.colors, addon.ClassGuideQuests, Widgets.display
local Pictures = addon.GuidePictures
-- Guida di classe › Missioni: on the left the class quests by level, on the
-- right the guide of the chosen one: its title with what it gives, what to
-- bring and the steps, the open one with its map. It is a mode of
-- ClassGuideView, which owns the page and its column of blocks. The title and
-- the map are in ClassGuideQuestsNow.lua, the steps in ClassGuideQuestsSteps.lua.
local View = addon.ClassGuideView

local rowHeight, rowGap = 54, 5

-- The player's race; nil shows every way.
function View:race()
    local member = self:member()
    return member and member.raceID
end

function View:hasQuests()
    return #Quests.list(self.classID, self:race()) > 0
end

-- Where a step leads now. In progress it is the objective still to do, which
-- its map button opens too.
function View:questGoal(state)
    if not state.quest then
        return nil
    elseif state.state == "active" then
        return (addon.Navigation.questPlace(self.core.platform, state.quest))
    end
    return addon.QuestPlaces[state.state == "ready" and "finish" or "start"](state.quest)
end

-- Reads the journal again: rows of Quests.list with the way the player is on
-- (or chose), its progress and a mark that changes with it.
function View:readQuests()
    local platform, rows, marks = self.core.platform, Quests.list(self.classID, self:race()), {}
    local before = {}
    for _, row in ipairs(self.quests or {}) do
        before[row.chain.id] = row
    end
    for index, row in ipairs(rows) do
        local best
        for number, path in ipairs(row.paths) do
            local states, done, current = Quests.progress(platform, row.chain, path.steps, self.level)
            local at = states[current or 1].state
            local weight = done + ((at == "active" or at == "ready") and 0.5 or 0)
            path.reading = { states = states, done = done, current = current }
            if not best or weight > best.weight then
                best = { number = number, weight = weight }
            end
        end
        local old = before[row.chain.id]
        row.picked = old and old.picked
        row.way = row.picked or best.number
        rows[index] = row
        self.sizeOfQuest(row)
        -- A step in progress moves to another zone when an objective ends.
        local now = row.reading.states[row.reading.current]
        local goal = now and now.state == "active" and self:questGoal(now)
        marks[index] = row.mark .. (goal and goal.map or "")
    end
    self.quests = rows
    local mark = table.concat(marks, "|")
    local changed = mark ~= self.questMark
    self.questMark = mark
    return changed
end

-- What the list and the page need of the chosen way.
function View.sizeOfQuest(row)
    local path = row.paths[row.way]
    row.steps, row.reading = path.steps, path.reading
    local mark = {}
    for index, state in ipairs(row.reading.states) do
        mark[index] = state.state:sub(1, 2) .. (state.quest or "")
    end
    row.mark = table.concat(mark, ",")
end

-- The quest to open on: the one under way, the next to do, or the first.
function View:firstQuest()
    local offered
    for _, row in ipairs(self.quests) do
        local current = row.reading.current
        local state = current and row.reading.states[current].state
        if state == "active" or state == "ready" or state == "offer" and row.reading.done > 0 then
            return row.chain.id
        end
        offered = offered or state == "offer" and row.chain.id
    end
    return offered or self.quests[1] and self.quests[1].chain.id
end

function View:currentQuest()
    for _, row in ipairs(self.quests or {}) do
        if row.chain.id == self.quest then
            return row
        end
    end
end

--- Opens the guide of a class quest; without one, or with one no guide has,
--- the list on the quest to do now.
function View:openQuest(id)
    if not self.classID or not self:hasQuests() then
        return
    end
    self:showQuests()
    local row, way, step = Quests.find(self.classID, self:race(), id)
    if row then
        -- Before the quest there is its item to get: the page opens on what is to do now.
        local before = row.paths[way].steps[step - 1]
        self:chooseQuest(row.chain.id, way, not (before and before.get) and step or nil)
    end
end

function View:showQuests()
    self.questMode = true
    self:readQuests()
    self.quest = self:currentQuest() and self.quest or self:firstQuest()
    self.questZone, self.questOpen = nil, nil
    self.scroll:SetVerticalScroll(0)
    self.questReveal = true
    self:rearrange()
    self:tabChanged()
end

--- `step` opens on that step in place of the one to do now.
function View:chooseQuest(id, way, step)
    self.quest, self.questZone, self.questOpen = id, nil, nil
    local row = self:currentQuest()
    if row and way and way ~= row.way then
        row.way, row.picked = way, way
        self.sizeOfQuest(row)
    end
    if row and step ~= row.reading.current then
        self.questOpen = step
    end
    self.scroll:SetVerticalScroll(0)
    self.questReveal = true
    self:layoutList()
    self:layoutPanel()
end

-- The list -----------------------------------------------------------------------

local function newRow(self)
    local row = Theme.surface(self.listScroll.content, function(control)
        self:chooseQuest(control.quest)
    end)
    row:SetHeight(rowHeight)
    Theme.roundSurface(row, colors.divider)
    row.icon = Pictures.picture(row, 34)
    row.icon:EnableMouse(false)
    row.icon:SetPoint("LEFT", 10, 0)
    row.badge = CreateFrame("Frame", nil, row.icon)
    row.badge:SetSize(18, 18)
    row.badge:SetPoint("CENTER", row.icon, "BOTTOMRIGHT", -1, 1)
    Theme.disc(row.badge, 18, colors.emerald, "BORDER", 0):SetPoint("CENTER")
    Theme.icon(row.badge, "check", 12, colors.text):SetPoint("CENTER")
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 56, -10)
    row.name:SetPoint("RIGHT", -8, 0)
    row.name:SetWordWrap(false)
    row.meta = Theme.text(row, "meta", colors.muted)
    row.meta:SetPoint("TOPLEFT", 56, -29)
    row.meta:SetPoint("RIGHT", -8, 0)
    row.meta:SetWordWrap(false)
    -- Names and states can be cut in a narrow list.
    Theme.hint(row, function(control)
        return control.name:GetText(), { control.meta:GetText() }
    end)
    return row
end

function View:questIcon(icon)
    if icon.item then
        return Widgets.itemTexture(icon.item) or 134400
    end
    return (select(2, Quests.spell(self.core.platform, self.classID, icon.spell)))
end

local function questMeta(row)
    local current, chain = row.reading.current, row.chain
    local state = current and row.reading.states[current].state
    if not current then
        return L.classQuestLevel:format(chain.level) .. " · " .. L.classQuestStates.done, colors.successText
    elseif state == "ready" then
        return L.classQuestStates.ready, colors.successText
    elseif state == "active" or row.reading.done > 0 then
        return #row.steps > 1 and L.classQuestAt:format(current, #row.steps) or L.classQuestStates.active,
            colors.goldTitle
    elseif state == "level" then
        return L.classGuideFrom:format(chain.level), colors.muted
    end
    return L.classQuestLevel:format(chain.level) .. " · " .. L.classQuestStates.offer, colors.goldTitle
end

function View:layoutQuestList()
    local y = 6
    self.questRows = self.questRows or {}
    for index, entry in ipairs(self.quests) do
        local row = self.questRows[index] or newRow(self)
        self.questRows[index] = row
        local chosen = entry.chain.id == self.quest
        row.quest = entry.chain.id
        row:SetWidth(self.rowWidth)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 6, -y)
        row.fill:SetColorTexture(unpack(chosen and colors.selected or colors.surface))
        Theme.setOutline(row.edges, chosen and colors.selectedEdge or colors.divider)
        row.icon.texture:SetTexture(self:questIcon(entry.chain.icon))
        row.badge:SetShown(entry.reading.current == nil)
        local meta, color = questMeta(entry)
        Theme.fitText(row.name, entry.chain.name, "body", self.rowWidth - 64)
        row.name:SetTextColor(unpack(chosen and colors.selectedText or colors.text))
        Theme.setText(row.meta, meta)
        row.meta:SetTextColor(unpack(color))
        row.icon.texture:SetAlpha(color == colors.muted and 0.5 or 1)
        row.name:SetShown(not self.compact)
        row.meta:SetShown(not self.compact)
        row:Show()
        y = y + rowHeight + rowGap
    end
    for index = #self.quests + 1, #self.questRows do
        self.questRows[index]:Hide()
    end
    self.listScroll.content:SetSize(self.rowWidth + 6, y)
end

function View:hideQuestList()
    for _, row in ipairs(self.questRows or {}) do
        row:Hide()
    end
end

--- "3 su 9 fatte", for the band.
function View:questSummary()
    local done = 0
    for _, row in ipairs(self.quests or {}) do
        done = done + (row.reading.current and 0 or 1)
    end
    return L.classQuestSummary:format(done, #(self.quests or {}))
end

-- Blocks of the guide ---------------------------------------------------------------

-- The name of an item; itemInfoUpdated draws again when it arrives.
function View:questItem(id)
    local name = addon.NameCatalog.itemName(self.core.platform, id)
    self.missing = self.missing or {}
    self.missing[id] = not name or nil
    return display(name or L.classGuideItemLoading)
end

function View:questName(step, id)
    if not id then
        return display(step[2])
    end
    local name = addon.NameCatalog.questName(self.core.platform, id)
    return display(name or addon.GameNames.quest(id, step[2]))
end

-- "Uzzek · The Barrens", for a place of QuestPlaces.
-- With the card of a step, the name is a link to the place.
function View:questWhere(place, card)
    if not place then
        return nil
    end
    local parts = {}
    local name = place.npc and display(addon.GameNames.npc(place.npc))
    if name and card and place.map and place.x then
        name = self.questLink(card, place, name)
    end
    parts[1] = name or nil
    parts[#parts + 1] = self:questZoneName(place.map)
    return #parts > 0 and table.concat(parts, " · ") or nil
end

function View:questZoneName(map)
    local name = map and (addon.NameCatalog.zoneName(self.core.platform, map) or L.rewardProfessionZones[map])
    return name and display(addon.GameNames.place(name)) or nil
end

-- Who gives a step: every person of the quests that lead to the same place.
function View:questGivers(step, card)
    local names, seen = {}, {}
    for _, id in ipairs(Quests.ids(step)) do
        local place = addon.QuestPlaces.start(id)
        local where = self:questWhere(place)
        if where and not seen[where] and #names < 3 then
            seen[where], names[#names + 1] = true, self:questWhere(place, card)
        end
    end
    return #names > 0 and table.concat(names, L.classQuestOr) or nil
end

-- A quest opens with its open step on screen: when many done ones stand before
-- it the page starts from the last of them.
local function revealStep(self, row)
    local scroll, height = self.scroll, self.scroll:GetHeight() or 0
    if not self.questReveal or height <= 0 then
        return
    end
    self.questReveal = nil
    local card = self.blocks.pools.questStep[self.questOpen or row.reading.current or 1]
    if card and card.top > height / 2 then
        -- The client can measure the new height of the content a moment later.
        if scroll.UpdateScrollChildRect then
            scroll:UpdateScrollChildRect()
        end
        scroll:SetVerticalScroll(math.max(0, math.min(card.top - 50, scroll.content:GetHeight() - height)))
    end
end

function View:layoutQuestPanel()
    local row, blocks = self:currentQuest(), self.blocks
    if not row then
        return
    end
    local chain = row.chain
    self.missing = nil
    blocks:begin(self.bodyWidth)
    self:questHead(row)
    if chain.bring and row.reading.current then
        self:questBring(chain.bring)
    end
    for index = 1, #row.steps do
        self:questStep(row, index)
    end
    blocks:title(L.classQuestTips)
    blocks:text(chain.about)
    for _, tip in ipairs(chain.tips or {}) do
        blocks:step(tip, nil, "watch", colors.goldTitle)
    end
    blocks:text(L.classQuestSource, true)
    blocks:finish()
    revealStep(self, row)
end
