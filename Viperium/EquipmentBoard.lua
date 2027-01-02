local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local P, Choices = addon.ComparisonPresentation, addon.EquipmentChoices
local colors = Theme.colors
-- The first look at Equipaggiamento: the worn pieces in a row, the best
-- choices for the one clicked and the dungeons that hold more than one. It
-- draws a model of EquipmentChoices; what a click does is up to the page.
local Board = {}
Board.__index = Board
addon.EquipmentBoard = Board

local headHeight, gap, pad = 40, 14, 18
-- The narrowest cell that still holds the whole name of its slot.
local cellHeight, cellIcon, cellMinimum = 98, 48, 56
local choiceHeight, statHeight = 54, 26
local cardHeight, cardIcon = 108, 24
-- Below this width the panel is one column with the choices under it.
local oneColumn = 700
-- Seconds the same choices stay before they are drawn again.
local redraw = 3
-- Seconds the client has to put a piece on before the page says what to do.
local patience = 3
local negative = Theme.hex("#F2A08F")
local tagText = Theme.hex("#0C1510")

local function line(parent, style, color, wrap)
    local region = Theme.text(parent, style, color)
    region:SetWordWrap(wrap == true)
    return region
end

local counted = addon.Widgets.counted

local function slotName(core, slot)
    if slot == "RangedSlot" then
        local members = core.roster and core.roster.members
        local member = members and members[core.character]
        local relic = member and L.equipmentRelic[member.classID]
        if relic then
            return relic
        end
    end
    return L.equipmentShort[slot] or L.equipmentSlots[slot] or L.upgradeUnknownSlot
end
Board.slotName = slotName

-- The places for which the game has almost nothing before the first dungeons.
local firstPieces = 15
local lateSlots = {
    HeadSlot = true,
    NeckSlot = true,
    ShoulderSlot = true,
    Finger0Slot = true,
    Finger1Slot = true,
    Trinket0Slot = true,
    Trinket1Slot = true,
}
local function later(core, slot)
    local member = core.roster and core.roster.members[core.character]
    return lateSlots[slot] and member and type(member.level) == "number" and member.level < firstPieces
end

-- The outline of an empty slot, as on the character sheet.
local function slotTexture(core, slot)
    local api = core.platform.api
    local paper = api.C_PaperDollInfo
    local read = paper and paper.GetInventorySlotInfo or api.GetInventorySlotInfo
    if type(read) ~= "function" then
        return nil
    end
    local ok, _, texture = pcall(read, slot)
    texture = ok and core.platform:plain(texture)
    return (type(texture) == "string" or type(texture) == "number") and texture or nil
end

Board.slotTexture = slotTexture

--- go = { guide(choice), action(choice), dungeon(key), lists(),
--- current(choice), wear(choice, again) }. `wear` asks the client to put a
--- piece of the bags on, `again` when a first time did nothing; without it such
--- a piece has its guide as the others.
function Board.new(core, parent, go)
    local self = setmetatable({
        core = core,
        go = go,
        cells = {},
        options = {},
        stats = {},
        cards = {},
        filter = "all",
    }, Board)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints()
    self.frame = frame
    self.title = line(frame, "bar", colors.goldTitle)
    self.title:SetPoint("TOPLEFT", 0, -7)
    self.title:SetText(L.equipmentWorn)
    self.counts = {}
    for index, color in ipairs({ colors.mint, colors.goldTitle, colors.gold, colors.secondary }) do
        self.counts[index] = line(frame, "body", color)
    end
    self.lists = Theme.actionButton(frame, "secondary", L.equipmentLists, 136, function()
        go.lists()
    end, 28)
    Theme.hint(self.lists, L.equipmentLists, { L.equipmentListsHint })
    self.lists:SetPoint("TOPRIGHT", 0, -2)
    self.scroll = Widgets.scrollFrame(frame)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT", 0, -headHeight)
    self.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    local content = self.scroll.content
    self.strip = CreateFrame("Frame", nil, content)
    -- With the joystick LT and RT go through the slots from anywhere.
    Theme.turning(self.strip, function()
        return self.cells
    end, function(cell)
        return cell.slot == self.slot
    end, true)
    self.strip.far = true
    Theme.shape(Theme.roundGround(self.strip, colors.well), "top")
    self:buildPanel(content)
    self.dungeonTitle = line(content, "bar", colors.goldTitle)
    self.dungeonTitle:SetText(L.equipmentDungeons)
    self.dungeonHint = line(content, "body", colors.muted)
    self.dungeonHint:SetPoint("LEFT", self.dungeonTitle, "RIGHT", 12, -1)
    self.dungeonHint:SetText(L.equipmentDungeonsHint)
    self.scroll:HookScript("OnSizeChanged", function()
        self:arrange()
    end)
    frame:Hide()
    return self
end

function Board:buildPanel(content)
    local go = self.go
    local panel = CreateFrame("Frame", nil, content)
    Theme.roundGround(panel, colors.surface)
    self.panel = panel
    self.icon = Theme.itemSlot(panel, 64)
    self.icon:SetPoint("TOPLEFT", pad, -pad)
    self.icon.compareTooltip = true
    self.kicker = line(panel, "body", colors.successText)
    self.name = line(panel, "bar", colors.text)
    self.instead = line(panel, "body", colors.secondary)
    self.gain = line(panel, "banner", colors.mint)
    self.gain:SetJustifyH("RIGHT")
    self.gainHint = line(panel, "meta", colors.secondary)
    self.gainHint:SetJustifyH("RIGHT")
    self.getTitle = line(panel, "panel", colors.goldTitle)
    self.getTitle:SetText(L.equipmentGet)
    self.effort = Theme.chip(panel, "gold", "")
    self.effort:EnableMouse(true)
    Theme.hint(self.effort, function()
        local effort = self.chosen and self.chosen.effort
        if effort then
            return L.equipmentEffort[effort], { L.equipmentEffortHint[effort] }
        end
    end)
    self.bis = Theme.chip(panel, "sky", "")
    self.bis:EnableMouse(true)
    Theme.hint(self.bis, function()
        local bis = self.chosen and self.chosen.bis
        if bis then
            return L.bisChip[bis], { L.bisHint[bis] }
        end
    end)
    self.place = line(panel, "body", colors.text, true)
    self.facts = addon.Facts.new(panel)
    self.guide = Theme.actionButton(panel, "primary", L.equipmentGuide, 130, function()
        if self.wearing then
            self:wear()
        elseif self.chosen then
            go.guide(self.chosen)
        end
    end, 34)
    self.action = Theme.actionButton(panel, "secondary", "", 130, function()
        if self.chosen and self.act then
            self.act()
        end
    end, 34)
    self.changes = line(panel, "panel", colors.goldTitle)
    self.changes:SetText(L.equipmentChanges)
    self.notice = line(panel, "bar", colors.goldTitle)
    self.noticeText = line(panel, "body", colors.secondary, true)
    self.filters = Theme.segmentedBar(panel, 32, function(key)
        self.filter = key
        self.picked = nil
        self:render()
    end)
end

function Board:cell(index)
    local cell = self.cells[index]
    if cell then
        return cell
    end
    local go = self.go
    cell = CreateFrame("Button", nil, self.strip)
    cell.fill = Theme.rectangle(cell, colors.surface)
    cell.fill:SetAllPoints()
    cell.mark = Theme.rectangle(cell, colors.goldTitle, "ARTWORK")
    cell.mark:SetPoint("TOPLEFT", 5, 0)
    cell.mark:SetPoint("TOPRIGHT", -5, 0)
    cell.mark:SetHeight(3)
    cell.icon = Theme.itemSlot(cell, cellIcon)
    cell.icon:SetPoint("TOP", 0, -11)
    cell:SetScript("OnClick", function()
        if self.staged and cell.slot == self.slot and self.chosen then
            return go.guide(self.chosen)
        end
        self:select(cell.slot)
    end)
    cell.swift = true
    cell:SetScript("OnEnter", function()
        -- With the joystick the piece shows where the choice stops.
        if self.staged and cell.slot ~= self.slot then
            self:select(cell.slot)
        end
    end)
    cell.name = line(cell, "meta", colors.text)
    cell.name:SetPoint("TOPLEFT", 1, -(cellIcon + 17))
    cell.name:SetPoint("TOPRIGHT", -1, -(cellIcon + 17))
    cell.name:SetJustifyH("CENTER")
    -- A better piece for this slot is in the bags.
    cell.tag = CreateFrame("Frame", nil, cell)
    local inset = Theme.pictureInset(cellIcon)
    cell.tag:SetSize(cellIcon - 2 * inset, 14)
    cell.tag:SetPoint("BOTTOM", cell.icon, 0, inset)
    cell.tag:SetFrameLevel(cell.icon:GetFrameLevel() + 2)
    Theme.rectangle(cell.tag, colors.success):SetAllPoints()
    cell.tag.text = line(cell.tag, "tag", tagText)
    -- The shadow is for light letters.
    if cell.tag.text.SetShadowColor then
        cell.tag.text:SetShadowColor(0, 0, 0, 0)
    end
    cell.tag.text:SetPoint("CENTER")
    cell.tag.text:SetText(L.equipmentBagTag)
    cell.bar = Theme.progress(cell, 6, colors.gold)
    cell.bar:SetPoint("BOTTOMLEFT", 6, 6)
    self.cells[index] = cell
    return cell
end

function Board:option(index)
    local row = self.options[index]
    if row then
        return row
    end
    row = Theme.tableRow(self.panel, function()
        self.picked = row.choice and row.choice.link or nil
        self.pickedID = row.choice and row.choice.id
        self:render()
    end)
    row:SetHeight(choiceHeight)
    Widgets.itemIcon(row, 38, 8, true)
    row.compareTooltip = true
    row.name = line(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 56, -9)
    row.name:SetPoint("RIGHT", -64, 0)
    row.meta = line(row, "meta", colors.secondary)
    row.meta:SetPoint("TOPLEFT", 56, -29)
    row.meta:SetPoint("RIGHT", -64, 0)
    row.bis = Theme.chip(row, "sky", "")
    row.bis:SetPoint("TOPLEFT", 56, -28)
    row.gain = line(row, "body", colors.mint)
    row.gain:SetPoint("RIGHT", -8, 0)
    row.gain:SetJustifyH("RIGHT")
    self.options[index] = row
    return row
end

function Board:stat(index)
    local row = self.stats[index]
    if row then
        return row
    end
    row = { name = line(self.panel, "body", colors.secondary), value = line(self.panel, "body", colors.mint) }
    row.value:SetJustifyH("RIGHT")
    self.stats[index] = row
    return row
end

function Board:card(index)
    local card = self.cards[index]
    if card then
        return card
    end
    card = addon.PictureCard.new(self.scroll.content, self.core.platform, function(own)
        self.go.dungeon(own.data.key)
    end)
    card.pieces = {}
    self.cards[index] = card
    return card
end

--- Opens a slot; the same call from outside keeps the page where it is.
function Board:select(slot, piece)
    self.slot, self.filter = slot, "all"
    self.picked, self.pickedID = piece and piece.link, piece and piece.id
    self:render()
end

--- What the page shows from now on: a model of EquipmentChoices and whether
--- the scan is still at work. The page asks twice a second: the same model is
--- drawn again only now and then, for prices, names and bags that changed.
function Board:draw(model, reading, now)
    self.frame:Show()
    local turned = addon.PadEquipment.dress(self)
    if
        not turned
        and self.model == model
        and self.reading == reading
        and self.current == self:isCurrent(self.chosen)
        and self.wearing == self:wearState(self.chosen)
        and now < (self.drawnAt or 0) + redraw
        and now >= (self.drawnAt or 0)
    then
        return
    end
    self.model, self.reading, self.drawnAt = model, reading, now
    self:afterWearing()
    self:render()
end

-- Whether what is said of a choice still holds: a kept row waits for the scan.
-- What is to be put on comes from the bags as they are.
function Board:isCurrent(choice)
    if not choice or choice.entry.cached then
        return false
    end
    return choice.held or self.go.current(choice) and true or false
end

-- Where the button of a choice stands: nil for the guide, else "combat",
-- "asked" (just pressed), "late" (pressed, and still not worn), "updating" or
-- "ready".
function Board:wearState(choice)
    if not choice or not self.go.wear or choice.slot == "bags" or not Choices.atHand(choice) then
        return nil
    elseif self.core.platform:inCombat() then
        return "combat"
    end
    local asked = self.asked
    if asked and asked.slot == choice.slot and Choices.same(asked, choice) then
        local since = (self.core.platform:time() or 0) - asked.at
        return since >= 0 and since < patience and "asked" or "late"
    end
    return self:isCurrent(choice) and "ready" or "updating"
end

--- The button «Indossa».
function Board:wear()
    local choice = self.chosen
    local state = self:wearState(choice)
    if state == "ready" or state == "late" then
        if self.go.wear(choice, state == "late") then
            local now = self.core.platform:time() or 0
            self.asked = { id = choice.id, link = choice.link, slot = choice.slot, at = now }
        end
    end
    self:render()
end

-- A piece asked for and now worn leaves its place to the next one in the bags,
-- while the page is still on its slot.
function Board:afterWearing()
    local asked = self.asked
    local row = asked and self.model.bySlot[asked.slot]
    if row and Choices.same(row.worn, asked) then
        self.asked = nil
        if self.slot == asked.slot and self.model.ready > 0 and not row.wear then
            self.slot, self.filter, self.picked, self.pickedID = nil, "all", nil, nil
            addon.PadEquipment.begin(self)
        end
    end
end

-- The slot to open first: the one with the most to gain, what is already in
-- the bags before the rest.
local function firstSlot(model)
    local found
    for _, row in ipairs(model.slots) do
        local best = row.choices[1]
        local ready = row.wear ~= nil
        if
            best
            and (not found or ready and not found.ready or ready == found.ready and best.value > found.value)
        then
            found = { slot = row.slot, value = best.value, ready = ready }
        end
    end
    return found and found.slot or model.slots[1].slot
end

--- The choices of the open slot under the filter, and the chosen one.
function Board:listed()
    local row = self.model.bySlot[self.slot]
    self.beside = self.staged and #row.choices == 0 and (row.better or row.keeps) or nil
    if self.beside then
        -- The stronger of two rings: with the joystick the choices of the other are
        -- shown here, instead of a panel that only names the other place.
        row = self.model.bySlot[self.beside]
    end
    if self.filter ~= "all" then
        local rows = {}
        for _, choice in ipairs(row.all) do
            if choice.filters[self.filter] then
                rows[#rows + 1] = choice
            end
        end
        rows = Choices.pick(rows)
        if #rows > 0 then
            return rows, row
        end
        self.filter = "all"
    end
    return row.choices, row
end

function Board:render()
    local model = self.model
    if not model then
        return
    end
    if not self.slot or not model.bySlot[self.slot] then
        self.slot = firstSlot(model)
    end
    local list, row = self:listed()
    local chosen
    for _, choice in ipairs(list) do
        if choice.id == self.pickedID and choice.link == self.picked then
            chosen = choice
        end
    end
    self.chosen = chosen or list[1]
    self.shown, self.row = list, row
    self:renderCounts()
    self:renderStrip()
    self:renderFilters()
    self:renderChosen()
    self:renderOptions()
    self:renderDungeons()
    self:arrange()
end

function Board:renderCounts()
    local model = self.model
    local texts = {
        model.ready > 0 and counted(L.equipmentReady, model.ready) or "",
        model.much > 0 and counted(L.equipmentMuch, model.much) or "",
        model.little > 0 and counted(L.equipmentLittle, model.little) or "",
        model.fine > 0 and counted(L.equipmentFine, model.fine) or "",
    }
    for index, region in ipairs(self.counts) do
        Theme.setText(region, texts[index])
    end
end

function Board:renderStrip()
    for index, row in ipairs(self.model.slots) do
        local cell = self:cell(index)
        local selected = row.slot == self.slot
        cell.slot = row.slot
        cell.fill:SetShown(selected)
        cell.mark:SetShown(selected)
        local worn = row.worn
        Theme.setItemSlot(cell.icon, worn and worn.id, worn and worn.link)
        if not worn then
            local bags = row.slot == "bags" and "Interface\\Icons\\INV_Misc_Bag_08"
            local texture = bags or slotTexture(self.core, row.slot)
            cell.icon.itemIcon:SetTexture(texture or nil)
            cell.icon.itemIcon:SetShown(texture and true or false)
        end
        cell.icon:SetAlpha((worn or row.slot == "bags") and 1 or 0.55)
        cell.name:SetTextColor(unpack(selected and colors.text or colors.secondary))
        cell.tag:SetShown(row.wear ~= nil)
        cell.quality = row.quality
        cell:Show()
    end
    for index = #self.model.slots + 1, #self.cells do
        self.cells[index]:Hide()
    end
end

function Board:renderFilters()
    local present = { all = true }
    for _, choice in ipairs(self.row.all) do
        for key in pairs(choice.filters) do
            present[key] = true
        end
    end
    local items = {}
    for _, key in ipairs({ "all", "dungeon", "quest", "guild", "auction" }) do
        if present[key] then
            items[#items + 1] = { key, L.equipmentFilters[key] }
        end
    end
    self.filters:SetShown(#items > 1 and #self.row.choices > 0)
    self.filters:set(items)
    self.filters:select(self.filter)
end

-- The main button: what is in the bags is put on from here, the rest has a
-- guide.
function Board:renderButton(choice)
    local state = self:wearState(choice)
    self.wearing = state
    -- What is in the bank, or a bag among the others, is taken without a guide.
    self.guide:SetShown(
        state ~= nil or not (choice.owned == "bank" or choice.owned and choice.slot == "bags")
    )
    Theme.setText(self.guide.label, state and L.equipmentWear or L.equipmentGuide)
    self.guide:SetWidth(math.max(120, math.ceil(Theme.textWidth(self.guide.label, 7)) + 32))
    if state then
        local why = state == "asked" and L.why.wearing or L.why[state]
        Theme.allow(self.guide, state == "ready" or state == "late", why)
    else
        Theme.allow(self.guide, not choice.entry.cached, L.why.updating)
    end
end

-- Where the piece is, or what to do when the client did not put it on.
function Board:placeText(choice)
    if self.wearing == "late" then
        return L.equipmentNotWorn
    elseif choice.with then
        return L.equipmentAtHandPair:format(Widgets.display(addon.GameNames.item(choice.with.name)))
    end
    return choice.owned == "bags" and L.equipmentAtHand
        or choice.owned == "bank" and L.equipmentInBank
        or choice.place
        or ""
end

-- What stands beside the guide button: the shortest way to act on the choice.
function Board:renderAction(choice)
    local caption, act = self.go.action(choice)
    self.act = act
    self.action:SetShown(caption ~= nil)
    if caption then
        Theme.setText(self.action.label, caption)
        self.action:SetWidth(math.ceil(Theme.textWidth(self.action.label, 7)) + 32)
    end
end

function Board:renderChosen()
    local choice, row = self.chosen, self.row
    local shown = choice ~= nil
    self.current, self.wearing = self:isCurrent(choice), nil
    for _, region in ipairs({
        self.icon,
        self.kicker,
        self.name,
        self.instead,
        self.gain,
        self.gainHint,
        self.getTitle,
        self.effort,
        self.place,
        self.facts,
        self.guide,
        self.action,
        self.changes,
    }) do
        region:SetShown(shown)
    end
    self.bis:SetShown(shown and choice.bis ~= nil)
    if shown and choice.bis then
        Theme.setChip(self.bis, "sky", L.bisChip[choice.bis])
    end
    self.notice:SetShown(not shown)
    self.noticeText:SetShown(not shown)
    if not shown then
        local reading = self.reading and row.level ~= "fine"
        -- (`better` and `covered`: EquipmentChoices.build.)
        Theme.setText(
            self.notice,
            row.level == "fine" and L.equipmentFineTitle or slotName(self.core, row.slot)
        )
        Theme.setText(
            self.noticeText,
            row.wornBis and L.bisWorn[row.wornBis]
                or row.better and L.equipmentStronger:format(slotName(self.core, row.better))
                or row.keeps and L.equipmentStrongerKeeps:format(slotName(self.core, row.keeps))
                or row.covered and L.equipmentTwoHands
                or row.level == "fine" and L.equipmentFineText
                or reading and L.equipmentReading
                or later(self.core, row.slot) and L.equipmentLaterText
                or L.equipmentEmptyText
        )
        self.changed = {}
        for _, stat in ipairs(self.stats) do
            stat.name:Hide()
            stat.value:Hide()
        end
        return
    end
    local cached = choice.entry.cached
    local item = choice.result and choice.result.item or {}
    Theme.setItemSlot(self.icon, choice.id, choice.link)
    local current = self.current
    Theme.setText(
        self.kicker,
        not current and L.equipmentUpdating
            or self.beside and L.padEquipment.beside:format(slotName(self.core, self.beside))
            or choice == row.choices[1] and L.equipmentBest
            or L.equipmentChoice
    )
    self.kicker:SetTextColor(unpack(current and colors.successText or colors.muted))
    local name = cached and cached.name or Widgets.display(addon.GameNames.item(item.name))
    Theme.setText(self.name, name)
    self.name:SetTextColor(unpack(Theme.qualityColor(Theme.itemQuality(choice.id))))
    local bag = row.slot == "bags"
    local empty = not row.worn and not bag and not P.holds(choice.result)
    local replaced = empty and L.upgradeEmptySlot
        or cached and cached.replaces
        or choice.result and P.replaced(choice.result)
    Theme.setText(self.instead, P.instead(replaced or "", bag))
    -- The percentage, as in every list, and the points it comes from.
    local share = P.percent(choice.percent)
    Theme.setText(self.gain, share or P.points(choice.value))
    Theme.setText(
        self.gainHint,
        bag and L.upgradeBagSlot
            or share and L.comparisonPoints:format(P.points(choice.value))
            or L.equipmentPoints
    )
    Theme.setChip(
        self.effort,
        choice.effort == "guild" and "gold" or "green",
        L.equipmentEffort[choice.effort]
    )
    self.effort:SetShown(not choice.owned)
    Theme.setText(self.getTitle, choice.owned and L.equipmentWhere or L.equipmentGet)
    self:renderButton(choice)
    Theme.setText(self.place, self:placeText(choice))
    -- The first facts say where to go; the guide has the rest.
    local way = choice.ways[1]
    local how = way
        and not choice.owned
        and not way.who
        and addon.ItemSources.describe(self.core, choice.id, way.data)
    local facts = {}
    for _, fact in ipairs(how and how.facts or {}) do
        if type(fact) == "table" and fact[1] and #facts < 4 then
            facts[#facts + 1] = fact
        elseif type(fact) == "table" and fact.title then
            break
        end
    end
    self.facts:setFacts(facts)
    self.facts:SetShown(#facts > 0)
    self:renderAction(choice)
    self.changed = choice.result and P.statChanges(choice.result) or {}
    self.changes:SetShown(#self.changed > 0)
    for index = 1, math.max(#self.stats, #self.changed) do
        local change = self.changed[index]
        local stat = change and self:stat(index) or self.stats[index]
        stat.name:SetShown(change ~= nil)
        stat.value:SetShown(change ~= nil)
        if change then
            Theme.setText(stat.name, change.label)
            Theme.setText(stat.value, P.amount(change.value))
            stat.value:SetTextColor(unpack(change.value < 0 and negative or colors.mint))
        end
    end
end

function Board:renderOptions()
    local list = self.shown
    for index = 1, math.max(#list, #self.options) do
        local choice = list[index]
        local row = choice and self:option(index) or self.options[index]
        row.choice = choice
        row:SetShown(choice ~= nil)
        if choice then
            Widgets.setItem(row, choice.id, choice.link)
            local cached = choice.entry.cached
            Theme.setText(
                row.name,
                cached and cached.name or Widgets.display(addon.GameNames.item(choice.result.item.name))
            )
            row.name:SetTextColor(unpack(Theme.qualityColor(Theme.itemQuality(choice.id))))
            local effort = not choice.owned and L.equipmentEffortShort[choice.effort] or nil
            row.bis:SetShown(choice.bis ~= nil)
            if choice.bis then
                Theme.setChip(row.bis, "sky", L.bisShort[choice.bis])
            end
            row.meta:SetPoint("TOPLEFT", choice.bis and 56 + row.bis:GetWidth() + 8 or 56, -29)
            local apart = choice.place ~= "" and effort and " · " or ""
            Theme.setText(row.meta, choice.place .. apart .. (effort or ""))
            Theme.setText(row.gain, P.percent(choice.percent) or P.points(choice.value))
            Theme.selectRow(row, choice == self.chosen)
        end
    end
end

function Board:renderDungeons()
    local dungeons = self.model.dungeons
    self.dungeonTitle:SetShown(#dungeons > 0)
    self.dungeonHint:SetShown(#dungeons > 0)
    for index = 1, math.max(math.min(3, #dungeons), #self.cards) do
        local group = index <= 3 and dungeons[index] or nil
        local card = group and self:card(index) or self.cards[index]
        card.group = group
        card:SetShown(group ~= nil)
    end
end

-- The pieces of a dungeon card, in a line over its picture.
local function placePieces(card, group, width)
    local room = math.max(1, math.floor((width - 28 - 104) / (cardIcon + 6)))
    local count = math.min(#group.items, room, 6)
    for index = 1, math.max(count, #card.pieces) do
        local choice = index <= count and group.items[index] or nil
        local slot = card.pieces[index]
        if choice and not slot then
            slot = Theme.itemSlot(card.top, cardIcon)
            slot:SetPoint("BOTTOMLEFT", 14 + (index - 1) * (cardIcon + 6), 12)
            card.pieces[index] = slot
        end
        slot:SetShown(choice ~= nil)
        if choice then
            Theme.setItemSlot(slot, choice.id, choice.link)
        end
    end
    card.pieceText = card.pieceText or line(card.top, "body", colors.text)
    card.pieceText:ClearAllPoints()
    card.pieceText:SetPoint("BOTTOMLEFT", 14 + count * (cardIcon + 6) + 4, 16)
    Theme.setText(card.pieceText, L.equipmentPieces:format(#group.items))
end

local function put(region, x, y, width)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", x, -y)
    if width then
        region:SetWidth(width)
    end
    return math.ceil(region.GetStringHeight and region:GetStringHeight() or region:GetHeight() or 0)
end

function Board:arrangeHead(width)
    local x = math.ceil(Theme.textWidth(self.title, 11)) + 16
    local free = width - (self.lists:GetWidth() + (self.reserved or 0)) - 12
    for _, region in ipairs(self.counts) do
        local wide = math.ceil(Theme.textWidth(region, 7))
        local fits = wide > 0 and x + wide <= free
        region:SetShown(fits)
        if fits then
            region:ClearAllPoints()
            region:SetPoint("TOPLEFT", x, -11)
            x = x + wide + 14
        end
    end
end

-- Red when much better pieces are within reach, gold halfway, green when
-- there is nothing better.
local function qualityColor(quality)
    local from, to, part = colors.danger, colors.gold, quality * 2
    if quality > 0.5 then
        from, to, part = colors.gold, colors.success, quality * 2 - 1
    end
    local mixed = {}
    for index = 1, 3 do
        mixed[index] = from[index] + (to[index] - from[index]) * part
    end
    return mixed
end

function Board:arrangeStrip(width, columns)
    local count = #self.model.slots
    -- A narrow window takes two rows rather than unreadable names.
    columns = columns or width / count >= cellMinimum and count or math.ceil(count / 2)
    local wide = math.floor(width / columns)
    for index = 1, count do
        local cell = self.cells[index]
        local column, line_ = (index - 1) % columns, math.floor((index - 1) / columns)
        cell:SetSize(wide, cellHeight)
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", column * wide, -line_ * cellHeight)
        -- The row that touches the board is joined to it, over its corners too.
        local joined = line_ == math.ceil(count / columns) - 1
        local unit = Theme.shape(cell.fill, joined and "top" or "fill") and Theme.cornerUnit or 1
        cell.fill:SetPoint("BOTTOMRIGHT", 0, joined and -5 * unit or 0)
        Theme.fitText(cell.name, slotName(self.core, cell.slot), "meta", wide - 2)
        local quality = cell.quality
        cell.bar:SetWidth(wide - 12)
        -- A sliver of red stays where nothing good is worn.
        Theme.setProgress(
            cell.bar,
            quality and math.max(quality, 0.08) or 0,
            wide - 12,
            quality and qualityColor(quality)
        )
    end
    local height = math.ceil(count / columns) * cellHeight
    self.strip:ClearAllPoints()
    self.strip:SetPoint("TOPLEFT")
    self.strip:SetSize(width, height)
    return height
end

-- The chips of the chosen piece: beside the title, whose line ends at `y`, when
-- its column has room for all of them, else under it. Returns the height they add.
function Board:arrangeChips(top, y, width)
    local chips, title = { self.effort, self.bis }, math.ceil(Theme.textWidth(self.getTitle, 9)) + 12
    local taken = title - 6
    for _, chip in ipairs(chips) do
        taken = taken + (chip:IsShown() and chip:GetWidth() + 6 or 0)
    end
    if taken <= width then
        addon.PageParts.flowChips(chips, pad + title, -top + 1, width - title)
        return 0
    end
    return addon.PageParts.flowChips(chips, pad, -(y + 6), width) + 6
end

-- The chosen piece in a column `width` wide; the height it takes.
function Board:arrangeChosen(width)
    if not self.chosen then
        local y = pad + put(self.notice, pad, pad, width - 2 * pad) + 8
        return y + put(self.noticeText, pad, y, width - 2 * pad) + pad
    end
    local gainWidth = 110
    local left = pad + 64 + 14
    local room = width - left - gainWidth - pad
    put(self.kicker, left, pad - 1, room)
    put(self.name, left, pad + 19, room)
    put(self.instead, left, pad + 47, room)
    self.gain:ClearAllPoints()
    self.gain:SetPoint("TOPRIGHT", self.panel, "TOPLEFT", width, -pad)
    self.gain:SetWidth(gainWidth)
    self.gainHint:ClearAllPoints()
    self.gainHint:SetPoint("TOPRIGHT", self.panel, "TOPLEFT", width, -(pad + 38))
    self.gainHint:SetWidth(gainWidth)
    local top = pad + 64 + 16
    local split = width - pad >= 460 and #self.changed > 0
    local how = split and math.floor((width - pad - 28) * 0.56) or width - pad
    local y = top + math.max(20, put(self.getTitle, pad, top))
    y = y + self:arrangeChips(top, y, how) + 6
    y = y + put(self.place, pad, y, how) + 8
    if self.facts:IsShown() then
        self.facts:ClearAllPoints()
        self.facts:SetPoint("TOPLEFT", pad, -y)
        y = y + self.facts:arrange(how) + 10
    end
    local buttons = y
    self.guide:ClearAllPoints()
    self.guide:SetPoint("TOPLEFT", pad, -buttons)
    self.action:ClearAllPoints()
    if not self.guide:IsShown() then
        self.action:SetPoint("TOPLEFT", pad, -buttons)
        y = buttons + (self.action:IsShown() and 34 or 0)
    elseif self.guide:GetWidth() + self.action:GetWidth() + 12 > how and self.action:IsShown() then
        self.action:SetPoint("TOPLEFT", pad, -(buttons + 42))
        y = buttons + 76
    else
        self.action:SetPoint("LEFT", self.guide, "RIGHT", 12, 0)
        y = buttons + 34
    end
    local x, at, wide = pad, y + 16, width - pad
    if split then
        x, at = pad + how + 28, top
        wide = width - x
    end
    if #self.changed > 0 then
        at = at + math.max(20, put(self.changes, x, at)) + 4
        for index = 1, #self.changed do
            local stat = self.stats[index]
            put(stat.name, x, at, wide - 60)
            stat.value:ClearAllPoints()
            stat.value:SetPoint("TOPRIGHT", self.panel, "TOPLEFT", x + wide, -at)
            at = at + statHeight
        end
    end
    return math.max(y, #self.changed > 0 and at or 0) + pad
end

function Board:arrangeOptions(left, top, width)
    local y = top
    if self.filters:IsShown() then
        self.filters:ClearAllPoints()
        self.filters:SetPoint("TOPLEFT", left, -y)
        y = y + 32 + 6
    end
    for index = 1, #self.shown do
        local row = self.options[index]
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", left, -y)
        row:SetWidth(width)
        y = y + choiceHeight + 2
    end
    return y
end

-- What the page of the joystick has to keep whole on the screen.
Board.cardHeight = cardHeight

function Board:arrange()
    local width = self.scroll:GetWidth()
    if not self.model or type(width) ~= "number" or width < 100 then
        return
    end
    local content = self.scroll.content
    content:SetWidth(width)
    self:arrangeHead(self.frame:GetWidth() or width)
    if self.staged then
        return addon.PadEquipment.arrange(self, width)
    end
    local y = self:arrangeStrip(width)
    self.panel:ClearAllPoints()
    self.panel:SetPoint("TOPLEFT", 0, -y)
    local height
    if #self.shown == 0 then
        height = self:arrangeChosen(width - pad)
    elseif width < oneColumn then
        height = self:arrangeChosen(width - pad)
        height = self:arrangeOptions(pad, height, width - 2 * pad) + pad
    else
        local side = math.max(290, math.floor(width * 0.34))
        height = self:arrangeChosen(width - side - 2 * pad - 12)
        height = math.max(height, self:arrangeOptions(width - side - pad, pad, side) + pad - 4)
    end
    self.panel:SetSize(width, height)
    self:arrangeDungeons(y + height + 20, width)
end

-- The dungeons with more than one piece, under the rest; the page ends there.
function Board:arrangeDungeons(y, width)
    local count = 0
    for _, card in ipairs(self.cards) do
        count = count + (card.group and 1 or 0)
    end
    if count > 0 then
        put(self.dungeonTitle, 0, y)
        self.dungeonHint:SetShown(width >= 560)
        y = y + 32
        local columns = math.min(count, math.max(1, math.floor((width + gap) / (240 + gap))))
        local wide = math.floor((width - (columns - 1) * gap) / columns)
        -- One card alone is not a banner over the page.
        wide = math.min(wide, 420)
        for index = 1, count do
            local card, group = self.cards[index], self.cards[index].group
            card:SetSize(wide, cardHeight)
            card:ClearAllPoints()
            local column = (index - 1) % columns
            local row = math.floor((index - 1) / columns)
            card:SetPoint("TOPLEFT", column * (wide + gap), -(y + row * (cardHeight + gap)))
            addon.PictureCard.set(card, {
                key = group.key,
                title = Widgets.display(addon.DungeonCatalogue.name(self.core.platform, group.key)),
                subject = addon.Art.dungeonSubject(group.key),
                -- Room for the pieces under the name.
                info = " ",
                text = " ",
            })
            placePieces(card, group, wide)
        end
        y = y + math.ceil(count / columns) * (cardHeight + gap)
    end
    Widgets.fitScroll(self.scroll, y)
end
