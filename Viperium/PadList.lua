local _, addon = ...
local L, Theme, Parts = addon.L, addon.Theme, addon.PadParts
local colors, line = Theme.colors, Parts.line

-- A list with the sheet of the chosen row beside it, for who plays with the
-- joystick. The rows stay short, because the rest is in the sheet, which
-- changes when the choice stops on a row. LT and RT change the list: the names
-- of the one before and after stand beside the one shown. The page gives the
-- names, the rows and the sheets; here they are only drawn.
--
-- names = { { key, name, count } }. entry = { key, name, color, text, value,
-- classID, online, item, file, icon, verb, open, primary = { caption, run }, extra,
-- sheet }. The `extra` ones are not counted; sheet() gives { title, color, text,
-- subject } with what PadFacts.lua writes, only when it is looked at.
local List = {}
List.__index = List
addon.PadList = List

local share, between = 0.46, 28
local headHeight, rowHeight, rowGap, footHeight = 46, 62, 7, 26
local artHeight, portrait, padding = 150, 76, 26

-- The rows ---------------------------------------------------------------------

local function buildRow(self, row)
    local card = CreateFrame("Frame", nil, row)
    card:SetAllPoints()
    card:SetFrameLevel(row:GetFrameLevel() or 1)
    Theme.roundBox(card, colors.surface, colors.divider)
    -- What is written stands over the box.
    local front = CreateFrame("Frame", nil, row)
    front:SetAllPoints()
    front:SetFrameLevel((card:GetFrameLevel() or 1) + 2)
    row.avatar = Theme.roundAvatar(front, 40)
    row.avatar:SetPoint("LEFT", 12, 0)
    row.picture = front:CreateTexture(nil, "ARTWORK")
    row.picture:SetSize(38, 38)
    row.picture:SetPoint("LEFT", 13, 0)
    row.around = Theme.pictureEdge(front, row.picture, colors.frame, 38)
    row.icon = Theme.icon(front, "members", 30, colors.goldTitle)
    row.icon:SetPoint("CENTER", front, "LEFT", 32, 0)
    row.name = line(front, "padHead", colors.text)
    row.text = line(front, "padNote", colors.secondary)
    row.value = line(front, "padHead", colors.text)
    row.value:SetPoint("RIGHT", -16, 0)
    row.value:SetJustifyH("RIGHT")
    row.hover:SetAlpha(0)
    row.rule:SetAlpha(0)
    row:SetScript("OnClick", function()
        if row.data and row.data.open then
            row.data.open()
        end
    end)
    row:SetScript("OnEnter", function()
        self:tell(row.data)
    end)
end

-- One of the four: a class, an item, a picture of the game or a sign of ours.
local function writePicture(holder, entry)
    holder.avatar:SetShown(entry.classID ~= nil)
    holder.picture:SetShown(entry.item ~= nil or entry.file ~= nil)
    holder.around:SetShown(entry.item ~= nil)
    holder.icon:SetShown(entry.icon ~= nil)
    if entry.classID then
        Theme.setRoundAvatar(holder.avatar, entry.name, entry.color, entry.online)
        addon.Art.setPortrait(holder.avatar, entry.classID)
    elseif entry.item then
        holder.picture:SetTexture(addon.Widgets.itemTexture(entry.item) or 134400)
    elseif entry.file then
        holder.picture:SetTexture(entry.file)
    elseif entry.icon then
        Theme.setIcon(holder.icon, entry.icon, colors.goldTitle)
    end
end

-- A long list gives its rows unmade, { key, make }: each is written once it is seen.
local function made(entry)
    if entry and entry.make then
        local make = entry.make
        entry.make = nil
        for name, value in pairs(make()) do
            entry[name] = value
        end
    end
    return entry
end

local function drawRow(row, entry)
    made(entry)
    -- The choice stays on the same one when the list is made again.
    row.data, row.entry = entry, entry.key
    row:SetHeight(rowHeight - rowGap)
    writePicture(row, entry)
    Theme.setText(row.value, entry.value or "")
    local width = (row:GetWidth() or 0) - 66 - 16
    local value = entry.value and math.ceil(Theme.textWidth(row.value, 9)) + 12 or 0
    local text = entry.text and entry.text ~= ""
    row.name:SetPoint("LEFT", 66, text and 11 or 0)
    row.text:SetPoint("LEFT", 66, -12)
    row.name:SetTextColor(unpack(entry.color or colors.text))
    for region, written in pairs({ [row.name] = entry.name, [row.text] = entry.text or "" }) do
        region:SetWidth(width - value)
        Theme.fitText(region, written, region.style, width - value)
    end
end

-- How many there are and where the choice is; the last row fades when others
-- follow, since there is no bar to tell it.
local function writeFoot(self)
    local at, many = nil, 0
    for _, entry in ipairs(self.entries) do
        many = entry.extra and many or many + 1
        at = entry.key == self.focus and not entry.extra and many or at
    end
    Theme.setText(self.count, at and many > 1 and L.padList.place:format(at, many) or "")
    local scroll = self.table.scroll
    local below = self.table.total - (scroll:GetVerticalScroll() or 0) - (scroll:GetHeight() or 0)
    self.fade:SetShown(below > rowGap + 1)
    self.above:SetShown((scroll:GetVerticalScroll() or 0) > 1)
end

-- The sheet --------------------------------------------------------------------

local function buildSheet(self)
    local sheet = CreateFrame("Frame", nil, self.pane)
    sheet:SetPoint("TOPRIGHT")
    sheet:SetPoint("BOTTOMRIGHT", 0, 12)
    Theme.roundGround(sheet, colors.surface)
    sheet.art = addon.Art.banner(sheet, self.core.platform, colors.surface, true)
    sheet.art:SetPoint("TOPRIGHT", -2, -2)
    sheet.art:SetHeight(artHeight)
    local fade = sheet.art.canvas:CreateTexture(nil, "OVERLAY", nil, 2)
    fade:SetPoint("BOTTOMLEFT")
    fade:SetPoint("BOTTOMRIGHT")
    fade:SetHeight(artHeight * 0.5)
    local red, green, blue = unpack(colors.surface)
    Theme.gradient(fade, { red, green, blue, 1 }, { red, green, blue, 0 })
    local front = CreateFrame("Frame", nil, sheet)
    front:SetAllPoints()
    front:SetFrameLevel((sheet:GetFrameLevel() or 1) + 6)
    sheet.front = front
    front.avatar = Theme.roundAvatar(front, portrait)
    front.avatar:SetPoint("TOPLEFT", padding, -34)
    front.picture = front:CreateTexture(nil, "ARTWORK")
    front.picture:SetSize(portrait - 8, portrait - 8)
    front.picture:SetPoint("CENTER", front.avatar)
    front.around = Theme.pictureEdge(front, front.picture, colors.frame, portrait - 8)
    front.icon = Theme.icon(front, "members", portrait - 20, colors.goldTitle)
    front.icon:SetPoint("CENTER", front.avatar)
    sheet.title = line(front, "padLarge", colors.goldBright)
    sheet.title:SetPoint("TOPLEFT", padding + portrait + 20, -40)
    sheet.text = line(front, "padHead", colors.text)
    sheet.text:SetPoint("TOPLEFT", padding + portrait + 20, -78)
    sheet.facts = addon.PadFacts.new(front)
    self.gold = Parts.signed(front, "primary", "PAD3", function()
        local entry = self.shown
        if entry and entry.primary then
            entry.primary[2]()
        end
    end)
    self.accept = Parts.signed(front, nil, "PAD1")
    return sheet
end

-- Fills the sheet down to the buttons: what has no room is left to the page
-- that A opens.
local function writeSheet(self, entry)
    local sheet = self.sheet
    local data = entry and entry.sheet and entry.sheet()
    sheet:SetShown(data ~= nil)
    if not data then
        return
    end
    local front, width = sheet.front, self.right - 2 * padding
    writePicture(front, entry)
    sheet.art:SetShown(data.subject ~= nil)
    if data.subject and sheet.subject ~= data.subject then
        sheet.subject = data.subject
        sheet.art:set(data.subject)
    end
    sheet.title:SetTextColor(unpack(data.color or colors.goldBright))
    addon.PadFacts.fit(sheet.title, data.title, width - portrait - 20)
    addon.PadFacts.fit(sheet.text, data.text, width - portrait - 20)
    -- The picture begins near the end of what is written: under it, only its shade.
    local written = math.max(Theme.textWidth(sheet.title), Theme.textWidth(sheet.text))
    local free = self.right - padding - portrait - 20 - math.min(written, width - portrait - 20)
    sheet.art:SetWidth(math.floor(self.right * math.max(0.34, math.min(0.66, free / self.right + 0.12))))
    local floor = (sheet:GetHeight() or 0) - Parts.button - 2 * 18
    sheet.facts:write(data, padding, 136, width, floor)
    Parts.writeAnswers(self, entry, padding, -(floor + 18))
end

--- Shows an entry in the sheet: the one where the choice stopped.
function List:tell(entry)
    self.shown, self.focus = made(entry), entry and entry.key
    writeSheet(self, entry)
    writeFoot(self)
end

--- The next time it is drawn the choice is on the entry `key`, when it is there: what
--- was just made, or opened from elsewhere, is where B leads back.
function List:point(key)
    self.wanted = key
end

-- Goes to that entry. Returns its row, once it is in sight.
local function pointed(self)
    local key, at = self.wanted, nil
    self.wanted = nil
    for index, entry in ipairs(key and self.entries or {}) do
        at = entry.key == key and index or at
    end
    if at then
        self.focus = key
        -- With the one after in sight too: the last of the page fades.
        self.table:reveal(math.min(at + 1, #self.entries))
        self.table:reveal(at)
        for _, row in ipairs(self.table.rows) do
            if row.entry == key then
                return row
            end
        end
    end
end

local function place(entries, key)
    for index, entry in ipairs(entries) do
        if entry.key == key then
            return index
        end
    end
end

--- Draws the list `key` of `names` with its entries; `message` when there are
--- none.
function List:set(names, key, entries, message)
    local width = math.floor(self.pane:GetWidth() or 0)
    self.left = math.floor(width * share)
    self.right = width - self.left - between
    self.table.frame:SetWidth(self.left)
    self.sheet:SetWidth(self.right)
    self.names, self.at = names, 1
    for index, name in ipairs(names) do
        self.at = name[1] == key and index or self.at
    end
    local other = self.listed ~= key
    if other then
        self.listed = key
        self.table.scroll:SetVerticalScroll(0)
        self.focus = nil
    end
    self.bar:set(names, self.at, self.left)
    local was, at = place(self.entries, self.focus), place(entries, self.focus)
    self.entries = entries
    self.table:set(entries)
    if was and at and at ~= was then
        -- Somebody came or went above the chosen row: out of sight it would have no
        -- row, and the choice would pass to another one.
        self.table:reveal(at)
    end
    local ui, row = addon.GamepadPage.ui, pointed(self)
    if (row or other) and entries[1] and ui and ui.frame then
        -- Another list begins from its first row, also where the two have one in common.
        ui.frame.begin = row or self.table.rows[1]
    end
    self.empty:say(message)
    local shown
    for _, entry in ipairs(entries) do
        shown = entry.key == self.focus and entry or shown
    end
    self:tell(shown or entries[1])
end

--- The list and its sheet, over a whole pane; `onList(key)` when LT or RT ask for
--- another list.
function List.new(core, parent, onList)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetAllPoints()
    local self = setmetatable({ core = core, pane = pane, onList = onList }, List)
    self.entries, self.left = {}, 1
    self.bar = Parts.names(pane, core.platform, headHeight, function(key)
        self.onList(key)
    end)
    self.table = addon.ListTable.new(pane, {
        columns = {},
        headless = true,
        rowHeight = rowHeight,
        build = function(row)
            buildRow(self, row)
        end,
        draw = drawRow,
    })
    self.table.frame:SetPoint("TOPLEFT", 0, -headHeight)
    self.table.frame:SetPoint("BOTTOM", 0, footHeight)
    -- Without a bar: a little wider, for the gold frame around a row.
    self.table.scroll:SetPoint("TOPLEFT")
    self.table.scroll:SetPoint("BOTTOMRIGHT")
    if self.table.scroll.ScrollBar then
        self.table.scroll.ScrollBar:SetAlpha(0)
    end
    self.table.scroll:HookScript("OnVerticalScroll", function()
        writeFoot(self)
    end)
    local over = CreateFrame("Frame", nil, pane)
    over:SetPoint("BOTTOMLEFT", self.table.frame)
    over:SetPoint("BOTTOMRIGHT", self.table.frame)
    over:SetHeight(rowHeight * 0.8)
    over:SetFrameLevel((pane:GetFrameLevel() or 1) + 12)
    self.fade = over:CreateTexture(nil, "OVERLAY")
    self.fade:SetAllPoints()
    Theme.gradient(self.fade, Theme.hex("#141B18"), Theme.hex("#141B18", 0))
    -- And a row cut by the top of the list fades the same way.
    self.above = over:CreateTexture(nil, "OVERLAY")
    self.above:SetPoint("TOPLEFT", self.table.frame)
    self.above:SetPoint("TOPRIGHT", self.table.frame)
    self.above:SetHeight(rowHeight * 0.6)
    Theme.gradient(self.above, Theme.hex("#141B18", 0), Theme.hex("#141B18"))
    self.count = line(pane, "padNote", colors.secondary)
    self.count:SetPoint("TOPRIGHT", self.table.frame, "BOTTOMRIGHT", 0, -4)
    self.count:SetJustifyH("RIGHT")
    self.empty = addon.PageParts.notice(self.table.frame, "members", 24)
    self.sheet = buildSheet(self)
    return self
end
