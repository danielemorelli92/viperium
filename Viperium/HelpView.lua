local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, display = Theme.colors, addon.Widgets.display
local Matches = addon.HelpMatches

-- Compagni › Chi puoi aiutare: one row for each thing the player can do for a
-- guildmate, then who can help the player, always next to what can be had
-- alone. Nothing is sent from here: each button opens a whisper or a page.
local View = {}
View.__index = View
addon.HelpView = View

local rowHeight, headHeight, boxHeight = 48, 20, 132
local slot, needSlot, gap = 32, 24, 14

local function line(parent, style, color)
    local text = Theme.text(parent, style, color)
    text:SetWordWrap(false)
    return text
end

-- A title; pointing at it says what the list goes by.
local function heading(parent, title, hint)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetHeight(26)
    frame:EnableMouse(true)
    frame.title = line(frame, "bar", colors.goldTitle)
    frame.title:SetPoint("LEFT")
    frame.title:SetText(title)
    Theme.hint(frame, title, hint)
    return frame
end

-- What stands for an empty list: a sign, two or three words, and the way on
-- when there is one.
local function box(parent, icon, onClick)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetHeight(boxHeight)
    Theme.rectangle(frame, colors.surface):SetAllPoints()
    frame.icon = Theme.icon(frame, icon, 36)
    frame.text = line(frame, "body", colors.secondary)
    frame.text:SetPoint("TOP", frame.icon, "BOTTOM", 0, -8)
    if onClick then
        frame.action = Theme.actionButton(frame, "secondary", L.helpProfessions, 120, onClick, 28)
        frame.action:SetPoint("TOP", frame.text, "BOTTOM", 0, -8)
    end
    return frame
end

local function setBox(frame, text, action)
    Theme.setText(frame.text, text)
    frame.icon:ClearAllPoints()
    frame.icon:SetPoint("TOP", 0, action and -16 or -34)
    if frame.action then
        frame.action:SetShown(action or false)
    end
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

--- go = { upgrades(id), special(key), recipe(row), request(key), order(row), professions() }.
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
    self.getTitle = heading(content, L.helpGet, L.helpGetHint)
    local function caption(text)
        local head = line(content, "meta", colors.muted)
        head:SetText(text)
        return head
    end
    for index, text in ipairs({ L.helpWho, L.helpWhat, L.helpNeeds }) do
        self.heads[index] = caption(text)
    end
    self.getHeads = { caption(L.helpSlot), caption(L.helpAlone), caption(L.helpGuild) }
    self.empty = box(content, "groups", go.professions)
    self.getEmpty = box(content, "crafting")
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

-- An item with its name and a few words under it.
local function piece(parent)
    local part = CreateFrame("Frame", nil, parent)
    part:SetHeight(rowHeight)
    part.item = Theme.itemSlot(part, slot)
    part.item:SetPoint("LEFT")
    part.sign = Theme.icon(part, "quest", 26)
    part.sign:SetPoint("LEFT", 3, 0)
    part.name = line(part, "body", colors.text)
    part.under = line(part, "meta", colors.muted)
    return part
end

function View:giveRow(index)
    local row = self.rows[index]
    if row then
        return row
    end
    row = base(self.scroll.content, rowHeight)
    row.name = line(row, "panel", colors.text)
    row.class = line(row, "meta", colors.muted)
    row.what = piece(row)
    row.what.name:SetPoint("TOPLEFT", slot + 10, -7)
    row.what.name:SetPoint("RIGHT")
    row.what.under:SetPoint("TOPLEFT", slot + 10, -26)
    row.what.under:SetPoint("RIGHT")
    -- What is still to find: a green sign, or the material and how much.
    row.check = Theme.icon(row, "check", 14, colors.successText)
    row.need = Theme.itemSlot(row, needSlot)
    row.needs = line(row, "body", colors.secondary)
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
    row = base(self.scroll.content, rowHeight)
    row.place = line(row, "body", colors.text)
    row.place:SetPoint("LEFT")
    local function side(caption, onClick)
        local part = piece(row)
        part.item.compareTooltip = true
        part.sign:Hide()
        part.action = Theme.actionButton(part, "secondary", caption, 76, onClick, 28)
        part.action:SetPoint("RIGHT")
        part.gain = line(part, "panel", colors.mint)
        part.gain:SetPoint("RIGHT", part.action, "LEFT", -10, 0)
        part.gain:SetJustifyH("RIGHT")
        part.name:SetPoint("TOPLEFT", slot + 10, -7)
        part.under:SetPoint("TOPLEFT", slot + 10, -26)
        return part
    end
    row.alone = side(L.helpOpen, function()
        local alone = row.entry.alone
        if alone and alone.special then
            self.go.special(alone.special)
        else
            self.go.upgrades(alone and alone.id)
        end
    end)
    -- No list of Equipaggiamento yet, or nothing for this place: a way to look.
    row.none = Theme.actionButton(row, "secondary", L.helpSearch, 76, function()
        self.go.upgrades()
    end, 28)
    row.none:SetPoint("RIGHT", row.alone, "RIGHT")
    row.guild = side(L.helpOrder, function()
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
    return display(member and (member.name or member.target) or row.member or L.none)
end

local function slotNames(slots)
    local names = {}
    for index, key in ipairs(slots) do
        names[index] = index == 1 and L.equipmentSlots[key] or L.equipmentSlots[key]:lower()
    end
    return table.concat(names, ", ")
end

--- What a row says: what the member needs, a few words under it, and what the
--- player still has to find: { text, ready, item }.
function View:describe(entry)
    if entry.kind == "help" then
        return display(self.core.groups:label(entry.row)), L.helpJoin, { text = L.helpReady, ready = true }
    elseif entry.kind == "recipe" then
        local text = entry.bank and L.helpBank or L.helpReady
        return self:itemName(entry.item), L.helpWants, { text = text, ready = true }
    elseif entry.kind == "enchant" then
        return slotNames(entry.slots), L.helpEnchant, { text = L.helpAgree }
    end
    local name, under = self:itemName(entry.item), L.helpKit
    if entry.kind == "kit" then
        name = L.helpTimes:format(name, entry.count)
    elseif entry.kind == "bag" then
        under = entry.worn == 0 and L.helpBagEmpty or L.helpBagSmall:format(entry.worn)
    else
        under = (entry.kind == "gear" and L.helpEmpty or L.helpOld):format(L.equipmentSlots[entry.slot])
    end
    local materials = entry.materials
    if not materials then
        return name, under, { text = L.helpAgree }
    elseif materials.state == "all" then
        return name, under, { text = L.helpReady, ready = true }
    end
    local text = L.helpCount:format(materials.count)
    if materials.others > 0 then
        text = text .. "  " .. L.helpOthers:format(materials.others)
    end
    return name, under, { text = text, item = materials.id }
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
    local what, under, needs = self:describe(entry)
    Theme.setText(row.what.name, what)
    Theme.setText(row.what.under, under)
    row.what.item:SetShown(entry.item ~= nil)
    row.what.sign:SetShown(entry.item == nil)
    if entry.item then
        Theme.setItemSlot(row.what.item, entry.item)
    else
        Theme.setIcon(row.what.sign, entry.kind == "help" and "quest" or "crafting")
    end
    row.check:SetShown(needs.ready == true)
    row.need:SetShown(needs.item ~= nil)
    if needs.item then
        Theme.setItemSlot(row.need, needs.item)
    end
    Theme.setText(row.needs, needs.text)
    row.needs:SetTextColor(unpack(needs.ready and colors.successText or colors.secondary))
    row.needsLeft = needs.item and needSlot + 8 or needs.ready and 20 or 0
    Theme.setText(row.action, captions[entry.kind] or L.helpPropose)
    row.action:SetShown(captions[entry.kind] ~= nil or addon.GroupParts.canWhisper(self.core))
    Theme.allow(row.action, captions[entry.kind] ~= nil or entry.online, L.why.offline)
    row.name:SetAlpha(entry.online and 1 or 0.65)
end

function View:drawReceive(row, entry)
    row.entry = entry
    local capacity = entry.slot == "bags" and "capacity" or nil
    local function draw(part, id, link, under, delta, percent)
        Theme.setItemSlot(part.item, id, link)
        part.title, part.source = self:itemName(id), under or ""
        Theme.setText(
            part.gain,
            addon.ComparisonPresentation.brief({
                delta = delta,
                deltaRaw = delta,
                percent = percent,
                comparisonMetric = capacity,
            })
        )
    end
    Theme.setText(row.place, addon.EquipmentBoard.slotName(self.core, entry.slot))
    local alone, offer = entry.alone, entry.offer
    row.alone:SetShown(alone ~= nil)
    row.none:SetShown(alone == nil)
    if alone then
        draw(row.alone, alone.id, alone.link, alone.place, alone.value, alone.percent)
    end
    local comparison = offer.comparison
    draw(
        row.guild,
        offer.item,
        comparison.item.link,
        self:memberName(offer),
        comparison.delta,
        comparison.gainPercent
    )
end

-- One side of "Può aiutare te". In a narrow window the gain takes the place of
-- where the piece comes from, that its tooltip says too.
local function fitSide(part, width)
    local narrow = width < 300
    part:SetWidth(width)
    part.gain:SetShown(not narrow)
    for _, text in ipairs({ part.name, part.under }) do
        text:SetPoint("RIGHT", narrow and part.action or part.gain, "LEFT", -8, 0)
    end
    Theme.fitText(part.name, part.title or "", "body")
    Theme.setText(part.under, narrow and part.gain:GetText() or part.source or "")
    part.under:SetTextColor(unpack(narrow and colors.mint or colors.muted))
end

local function headings(heads, shown, left, top)
    for index, head in ipairs(heads) do
        head:SetShown(shown)
        head:ClearAllPoints()
        head:SetPoint("TOPLEFT", left[index], -top)
    end
end

function View:arrange()
    local width = self.scroll:GetWidth() or 0
    if width <= 0 then
        return
    end
    local content = self.scroll.content
    content:SetWidth(width)
    local gives, gets = self.giveCount or 0, self.getCount or 0
    local top = 0
    local function put(control, left, size)
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", left or 0, -top)
        control:SetWidth(size or width)
    end
    self.empty:SetShown(gives == 0)
    self.getEmpty:SetShown(gets == 0)
    local half = math.floor((width - 20) / 2)
    if gives == 0 and gets == 0 then
        -- Two empty lists stand side by side.
        headings(self.heads, false, { 0, 0, 0 }, 0)
        headings(self.getHeads, false, { 0, 0, 0 }, 0)
        put(self.giveTitle, 0, half)
        put(self.getTitle, half + 20, half)
        top = 32
        put(self.empty, 0, half)
        put(self.getEmpty, half + 20, half)
        Widgets.fitScroll(self.scroll, top + boxHeight + 8)
        return
    end
    put(self.giveTitle)
    top = top + 32
    local who, needs, action = 150, 116, 96 + gap
    local what = width - who - needs - action
    headings(self.heads, gives > 0, { 0, who, who + what }, top)
    top = top + (gives > 0 and headHeight or 0)
    for index = 1, gives do
        local row = self.rows[index]
        put(row)
        top = top + rowHeight
        row.name:SetPoint("TOPLEFT", 0, -6)
        row.name:SetWidth(who - gap)
        row.class:SetPoint("TOPLEFT", 0, -26)
        row.class:SetWidth(who - gap)
        row.what:SetPoint("LEFT", who, 0)
        row.what:SetWidth(what - gap)
        row.check:SetPoint("LEFT", who + what, 0)
        row.need:SetPoint("LEFT", who + what, 0)
        row.needs:SetPoint("LEFT", who + what + row.needsLeft, 0)
        row.needs:SetWidth(math.max(1, needs - row.needsLeft))
    end
    if gives == 0 then
        put(self.empty)
        top = top + boxHeight
    end
    top = top + 22
    put(self.getTitle)
    top = top + 32
    local place = 92
    local side = math.floor((width - place - 24) / 2)
    headings(self.getHeads, gets > 0, { 0, place, place + side + 24 }, top)
    top = top + (gets > 0 and headHeight or 0)
    for index = 1, gets do
        local row = self.receives[index]
        put(row)
        top = top + rowHeight
        row.place:SetWidth(place - 8)
        row.alone:SetPoint("LEFT", place, 0)
        fitSide(row.alone, side)
        row.guild:SetPoint("LEFT", place + side + 24, 0)
        fitSide(row.guild, side)
    end
    if gets == 0 then
        put(self.getEmpty)
        top = top + boxHeight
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
    -- The bag of a quest to do now is not in that list.
    local quest = addon.SpecialQuests.bag(self.core)
    if quest and quest.special.slots - quest.worn >= (best.bags and best.bags.value or 0) then
        best.bags = {
            id = quest.special.item,
            special = quest.special.key,
            value = quest.special.slots - quest.worn,
            place = L.upgradePilotSourceKinds.quest,
        }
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
    local learned = working or self.service.recipes
    setBox(
        self.empty,
        working and L.helpReading or learned and L.helpNobody or L.helpNoSkill,
        not learned and self.go.professions ~= nil
    )
    local own = core.roster.members[core.character]
    local offers = Matches.receive(self.service.offers, self:alone(), own and own.level)
    self.getCount = #offers
    for index, entry in ipairs(offers) do
        self:drawReceive(self:receiveRow(index), entry)
    end
    for index, row in ipairs(self.receives) do
        row:SetShown(index <= #offers)
    end
    setBox(self.getEmpty, working and L.helpReading or L.helpNobody)
    self:arrange()
end

function View:show()
    self.frame:Show()
    self:refresh()
end

function View:hide()
    self.frame:Hide()
end
