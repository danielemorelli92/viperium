local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, display = Theme.colors, addon.Widgets.display
local Matches = addon.HelpMatches

-- Aiuto › Chi puoi aiutare: one row for each thing the player can do for a
-- guildmate, then who can help the player, always next to what can be had
-- alone. Nothing is sent from here: each button opens a whisper or a page.
local View = {}
View.__index = View
addon.HelpView = View

local rowHeight, receiveHeight = 54, 56
local slot, gap = 38, 14

local function line(parent, style, color)
    local text = Theme.text(parent, style, color)
    text:SetWordWrap(false)
    return text
end

local function heading(parent, title, hint)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetHeight(26)
    frame.title = line(frame, "bar", colors.goldTitle)
    frame.title:SetPoint("LEFT")
    frame.title:SetText(title)
    frame.hint = line(frame, "body", colors.muted)
    frame.hint:SetPoint("LEFT", frame.title, "RIGHT", 12, -1)
    frame.hint:SetPoint("RIGHT")
    frame.hint:SetText(hint)
    return frame
end

local function base(parent, height)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(height)
    local rule = Theme.rectangle(row, colors.divider, "BORDER")
    rule:SetPoint("BOTTOMLEFT")
    rule:SetPoint("BOTTOMRIGHT")
    rule:SetHeight(1)
    return row
end

--- go = { upgrades(id), recipe(row), request(key), order(row), professions() }.
function View.new(core, parent, go)
    local self = setmetatable({ core = core, go = go, rows = {}, receives = {}, heads = {} }, View)
    self.service = Matches.new(core)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints()
    frame:Hide()
    self.frame = frame
    self.scroll = Widgets.scrollFrame(frame)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT")
    self.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    local content = self.scroll.content
    self.giveTitle = heading(content, L.helpGive, L.helpGiveHint)
    for index, text in ipairs({ L.helpWho, L.helpMisses, L.helpCan, L.helpNeeds }) do
        self.heads[index] = line(content, "meta", colors.muted)
        self.heads[index]:SetText(text)
    end
    self.empty = Theme.text(content, "body", colors.secondary)
    self.empty:SetWordWrap(true)
    self.rule = Theme.text(content, "meta", colors.muted)
    self.rule:SetWordWrap(true)
    self.rule:SetText(L.helpRule)
    self.getTitle = heading(content, L.helpGet, L.helpGetHint)
    self.getEmpty = Theme.text(content, "body", colors.secondary)
    self.getEmpty:SetWordWrap(true)
    self.scroll:HookScript("OnSizeChanged", function()
        if frame:IsVisible() then
            self:arrange()
        end
    end)
    frame:SetScript("OnUpdate", function()
        local now = core.platform:time() or 0
        if now >= (self.nextTick or 0) then
            self.nextTick = now + 0.05
            if self.service:advance(now) then
                self:refresh()
            end
        end
    end)
    return self
end

function View:giveRow(index)
    local row = self.rows[index]
    if row then
        return row
    end
    row = base(self.scroll.content, rowHeight)
    row.name = line(row, "panel", colors.text)
    row.class = line(row, "meta", colors.muted)
    row.misses = line(row, "body", colors.text)
    row.item = Theme.itemSlot(row, 32)
    row.can = line(row, "body", colors.text)
    row.needs = line(row, "body", colors.secondary)
    for _, text in ipairs({ row.misses, row.can, row.needs }) do
        text:SetWordWrap(true)
        if text.SetMaxLines then
            text:SetMaxLines(2)
        end
    end
    row.action = Theme.actionButton(row, "secondary", "", 96, function()
        self:act(row.entry)
    end, 28)
    row.action:SetPoint("RIGHT")
    self.rows[index] = row
    return row
end

function View:receiveRow(index)
    local row = self.receives[index]
    if row then
        return row
    end
    row = base(self.scroll.content, receiveHeight)
    local function side(onClick)
        local part = CreateFrame("Frame", nil, row)
        part:SetHeight(receiveHeight)
        part.item = Theme.itemSlot(part, slot)
        part.item:SetPoint("LEFT")
        part.item.compareTooltip = true
        part.kicker = line(part, "meta", colors.muted)
        part.kicker:SetPoint("TOPLEFT", slot + 10, -9)
        part.name = line(part, "body", colors.text)
        part.name:SetPoint("TOPLEFT", slot + 10, -28)
        part.action = Theme.actionButton(part, "secondary", "", 104, onClick, 28)
        part.action:SetPoint("RIGHT")
        part.gain = line(part, "panel", colors.mint)
        part.gain:SetPoint("RIGHT", part.action, "LEFT", -12, 0)
        part.gain:SetJustifyH("RIGHT")
        part.kicker:SetPoint("RIGHT", part.gain, "LEFT", -8, 0)
        part.name:SetPoint("RIGHT", part.gain, "LEFT", -8, 0)
        return part
    end
    row.alone = side(function()
        self.go.upgrades(row.entry.alone and row.entry.alone.id)
    end)
    row.guild = side(function()
        self.go.order(row.entry.offer)
    end)
    self.receives[index] = row
    return row
end

function View:itemName(id)
    return display(addon.NameCatalog.itemName(self.core.platform, id) or L.activityLootItemLoading)
end

function View:memberName(row)
    local member = self.core.roster and self.core.roster.members[row.guid]
    return display(member and member.name or row.member or L.none)
end

local function slotNames(slots)
    local names = {}
    for index, key in ipairs(slots) do
        names[index] = index == 1 and L.equipmentSlots[key] or L.equipmentSlots[key]:lower()
    end
    return table.concat(names, ", ")
end

--- The three texts of a row: what the member misses, what the player can do
--- and what the player still has to find ("ready" when nothing).
function View:describe(entry)
    local misses, can, needs, ready
    if entry.kind == "help" then
        misses = display(self.core.groups:label(entry.row))
        can = L.helpJoin
        needs, ready = L.helpNothing, true
    elseif entry.kind == "recipe" then
        misses = L.helpWants:format(self:itemName(entry.item))
        can = entry.bank and L.helpCopyBank or L.helpCopyBags
        needs, ready = L.helpNothing, true
    elseif entry.kind == "enchant" then
        misses = (entry.count == 1 and L.helpBareEnchantOne or L.helpBareEnchants):format(entry.count)
        can = L.helpEnchant:format(slotNames(entry.slots))
        needs = L.helpEnchantNeeds
    else
        if entry.kind == "kit" then
            misses = (entry.count == 1 and L.helpBareKitOne or L.helpBareKits):format(entry.count)
            can = L.helpTimes:format(self:itemName(entry.item), entry.count)
        else
            local place = L.equipmentSlots[entry.slot]
            misses = entry.kind == "gear" and L.helpEmpty:format(place)
                or L.helpOld:format(place, math.max(1, entry.level or 1))
            can = self:itemName(entry.item)
        end
        local materials = entry.materials
        if not materials then
            needs = L.helpMaterials
        elseif materials.state == "all" then
            needs, ready = L.helpAllMaterials, true
        elseif materials.others > 0 then
            needs = L.helpMissingMany:format(materials.count, self:itemName(materials.id), materials.others)
        else
            needs = L.helpMissing:format(materials.count, self:itemName(materials.id))
        end
    end
    return misses, can, needs, ready
end

local captions = { help = L.helpAnswer, recipe = L.helpOffer }

--- What the whisper starts with; the player reads it and sends it, or not.
function View:message(entry)
    if entry.kind == "enchant" then
        return L.helpWhisperEnchant:format(slotNames(entry.slots):lower())
    end
    local name, link = addon.DeliveryReader.itemInfo(self.core.platform, entry.item)
    return L.helpWhisperItem:format(link or name or L.helpWhisperPiece)
end

function View:act(entry)
    if entry.kind == "help" then
        self.go.request(entry.key)
    elseif entry.kind == "recipe" then
        self.go.recipe(entry)
    else
        addon.GroupParts.propose(self.core, entry, self:message(entry))
    end
end

function View:drawGive(row, entry)
    row.entry = entry
    local member = entry.member
    Theme.setText(row.name, display(member.name or member.target or L.none))
    row.name:SetTextColor(unpack(Theme.classColor(member.classID)))
    Theme.setText(
        row.class,
        member.className
                and display(
                    member.level and L.membersClassLevel:format(member.className, member.level)
                        or member.className
                )
            or ""
    )
    local misses, can, needs, ready = self:describe(entry)
    Theme.setText(row.misses, misses)
    Theme.setText(row.can, can)
    Theme.setText(row.needs, needs)
    row.needs:SetTextColor(unpack(ready and colors.successText or colors.secondary))
    row.item:SetShown(entry.item ~= nil)
    if entry.item then
        Theme.setItemSlot(row.item, entry.item)
    end
    Theme.setText(row.action, captions[entry.kind] or L.helpPropose)
    row.action:SetShown(captions[entry.kind] ~= nil or addon.GroupParts.canWhisper(self.core))
    row.action:SetEnabled(captions[entry.kind] ~= nil or entry.online)
    row.name:SetAlpha(entry.online and 1 or 0.65)
end

function View:drawReceive(row, entry)
    row.entry = entry
    local place = L.equipmentSlots[entry.slot]
    local function gain(value)
        return addon.EquipmentBoard.points(value)
    end
    local alone, offer = entry.alone, entry.offer
    row.alone.item:SetShown(alone ~= nil)
    row.alone.gain:SetShown(alone ~= nil)
    Theme.setText(row.alone.kicker, L.helpAlone:format(place))
    if alone then
        Theme.setItemSlot(row.alone.item, alone.id, alone.link)
        local name = self:itemName(alone.id)
        Theme.setText(row.alone.name, alone.place ~= "" and L.helpPlace:format(name, alone.place) or name)
        Theme.setText(row.alone.gain, gain(alone.value))
    else
        Theme.setText(row.alone.name, L.helpAloneNone)
    end
    row.alone.name:SetTextColor(unpack(alone and colors.text or colors.muted))
    Theme.setText(row.alone.action, alone and L.helpGuide or L.helpSearch)
    Theme.setItemSlot(row.guild.item, offer.item, offer.comparison.item.link)
    Theme.setText(row.guild.kicker, L.helpInGuild)
    Theme.setText(
        row.guild.name,
        L.helpPlace:format(self:itemName(offer.item), L.equipmentMakes:format(self:memberName(offer)))
    )
    Theme.setText(row.guild.gain, gain(offer.comparison.delta))
    Theme.setText(row.guild.action, L.helpOrder)
end

function View:arrange()
    local width = self.scroll:GetWidth() or 0
    if width <= 0 then
        return
    end
    local content = self.scroll.content
    content:SetWidth(width)
    local top = 0
    local function put(control, height, space)
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", 0, -top)
        control:SetWidth(width)
        top = top + (height or control:GetStringHeight() or 18) + (space or 0)
    end
    put(self.giveTitle, 30, 4)
    local count = self.giveCount or 0
    -- Narrow windows leave out the last column, which the button repeats.
    local wide = width >= 760
    local who, action = 150, 96 + gap
    local room = width - who - action
    local first = math.floor(room * (wide and 0.32 or 0.44))
    local second = wide and math.floor(room * 0.4) or room - first
    local left = { 0, who, who + first, who + first + second }
    local size = { who - gap, first - gap, second - gap, room - first - second - gap }
    for index, head in ipairs(self.heads) do
        head:SetShown(count > 0 and (index < 4 or wide))
        head:ClearAllPoints()
        head:SetPoint("TOPLEFT", content, "TOPLEFT", left[index], -top)
        head:SetWidth(math.max(1, size[index]))
    end
    top = top + (count > 0 and 22 or 0)
    for index, row in ipairs(self.rows) do
        if index <= count then
            put(row, rowHeight)
            row.name:SetPoint("TOPLEFT", 0, -8)
            row.name:SetWidth(size[1])
            row.class:SetPoint("TOPLEFT", 0, -30)
            row.class:SetWidth(size[1])
            row.misses:SetPoint("LEFT", left[2], 0)
            row.misses:SetWidth(size[2])
            row.item:SetPoint("LEFT", left[3], 0)
            local icon = row.item:IsShown() and 42 or 0
            row.can:SetPoint("LEFT", left[3] + icon, 0)
            row.can:SetWidth(size[3] - icon)
            row.needs:SetShown(wide)
            row.needs:SetPoint("LEFT", left[4], 0)
            row.needs:SetWidth(math.max(1, size[4]))
        end
    end
    top = top + 8
    self.empty:SetShown(count == 0)
    if count == 0 then
        put(self.empty, nil, 6)
    end
    put(self.rule, nil, 24)
    put(self.getTitle, 30, 4)
    local offers = self.getCount or 0
    local half = math.floor((width - 28) / 2)
    for index, row in ipairs(self.receives) do
        if index <= offers then
            put(row, receiveHeight)
            row.alone:SetPoint("LEFT")
            row.alone:SetWidth(half)
            row.guild:SetPoint("RIGHT")
            row.guild:SetWidth(half)
        end
    end
    self.getEmpty:SetShown(offers == 0)
    if offers == 0 then
        put(self.getEmpty, nil, 6)
    end
    Widgets.fitScroll(self.scroll, top + 8)
end

--- The best piece the player gets alone for each place, from the last list of
--- Equipaggiamento.
function View:alone()
    local rows = addon.UpgradeView.savedChoices(self.core)
    local best = {}
    for _, choice in ipairs(rows or {}) do
        if choice.slot and choice.effort and choice.effort ~= "guild" then
            local known = best[choice.slot]
            if not known or choice.value > known.value then
                best[choice.slot] = choice
            end
        end
    end
    return best
end

function View:refresh()
    local core = self.core
    local at = core.platform:serverTime()
    if not at then
        return
    end
    local working = self.service:working()
    local rows = self.service:rows(at)
    self.giveCount = #rows
    for index, entry in ipairs(rows) do
        self:drawGive(self:giveRow(index), entry)
    end
    for index, row in ipairs(self.rows) do
        row:SetShown(index <= #rows)
    end
    Theme.setText(
        self.empty,
        working and L.helpReading or self.service.recipes and L.helpNobody or L.helpNoSkill
    )
    local offers = Matches.receive(self.service.offers, self:alone())
    self.getCount = #offers
    for index, entry in ipairs(offers) do
        self:drawReceive(self:receiveRow(index), entry)
    end
    for index, row in ipairs(self.receives) do
        row:SetShown(index <= #offers)
    end
    Theme.setText(self.getEmpty, working and L.helpReading or L.helpNoOffer)
    self:arrange()
end

function View:show()
    self.frame:Show()
    self:refresh()
end

function View:hide()
    self.frame:Hide()
end
