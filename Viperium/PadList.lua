local _, addon = ...
local L, Theme, Keys, Parts = addon.L, addon.Theme, addon.GamepadKeys, addon.PadParts
local colors, line = Theme.colors, Parts.line

-- A list with the sheet of the chosen row beside it, for who plays with the
-- joystick. The rows stay short, because the rest is in the sheet, which
-- changes when the choice stops on a row. LT and RT change the list: the names
-- of the one before and after stand beside the one shown. The page gives the
-- names, the rows and the sheets; here they are only drawn.
--
-- names = { { key, name, count } }. entry = { key, name, color, text, value,
-- classID, online, item, icon, verb, open, primary = { caption, run }, extra,
-- sheet }. The `extra` ones are not counted; sheet() gives { title, color, text,
-- subject, facts = { { name, value } }, parts = { { title, { { icon, title,
-- text } } } } } only when it is looked at.
local List = {}
List.__index = List
addon.PadList = List

local share, between = 0.46, 28
local headHeight, rowHeight, rowGap, footHeight = 46, 62, 7, 26
local artHeight, portrait, padding = 150, 76, 26
local factHeight, nameShare = 36, 0.32

-- The names over the list ------------------------------------------------------

local function buildNames(self)
    local bar = CreateFrame("Frame", nil, self.pane)
    bar:SetPoint("TOPLEFT")
    bar:SetHeight(headHeight)
    -- Turned by LT and RT, whose pictures are its own (GamepadPage.lua).
    bar.views, bar.padSigned = true, true
    function bar.turn(step)
        local names = self.names or {}
        if #names < 2 then
            return false
        end
        self.onList(names[(self.at - 1 + step) % #names + 1][1])
        return true
    end
    bar.signs = {}
    for index, button in ipairs({ "PADLTRIGGER", "PADRTRIGGER" }) do
        local sign = bar:CreateTexture(nil, "ARTWORK")
        sign:SetSize(Parts.picture, Parts.picture)
        sign:SetPoint(index == 1 and "LEFT" or "RIGHT", 0, 3)
        sign.button = button
        bar.signs[index] = sign
    end
    bar.before = line(bar, "padBody", colors.secondary)
    bar.before:SetPoint("LEFT", Parts.picture + 12, 3)
    bar.after = line(bar, "padBody", colors.secondary)
    bar.after:SetPoint("RIGHT", -Parts.picture - 12, 3)
    bar.after:SetJustifyH("RIGHT")
    bar.now = line(bar, "padTitle", colors.goldBright)
    bar.now:SetPoint("CENTER", 0, 3)
    bar.now:SetJustifyH("CENTER")
    return bar
end

local function caption(name)
    return name and (name[3] and name[2] .. " " .. name[3] or name[2]) or ""
end

local function writeNames(self)
    local bar, names, platform = self.bar, self.names, self.core.platform
    local many = #names > 1
    local now = names[self.at]
    local side = math.floor((self.left - 2 * Parts.picture - 24) * 0.3)
    for index, sign in ipairs(bar.signs) do
        sign:SetShown(many)
        sign:SetAtlas(Keys.atlas(platform, sign.button))
        local region = index == 1 and bar.before or bar.after
        local step = index == 1 and -1 or 1
        -- With two lists the other one is named once.
        local named = #names > 2 or many and step == (self.at == 1 and 1 or -1)
        region:SetWidth(side)
        Theme.fitText(
            region,
            named and caption(names[(self.at - 1 + step) % #names + 1]) or "",
            "padBody",
            side
        )
    end
    local room = self.left - 2 * (side + Parts.picture + 20)
    bar.now:SetWidth(room)
    Theme.fitText(bar.now, caption(now), "padTitle", room)
end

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
    row.avatar:SetPoint("LEFT", 12)
    row.picture = front:CreateTexture(nil, "ARTWORK")
    row.picture:SetSize(38, 38)
    row.picture:SetPoint("LEFT", 13)
    row.around = Theme.pictureEdge(front, row.picture, colors.frame, 38)
    row.icon = Theme.icon(front, "members", 30, colors.goldTitle)
    row.icon:SetPoint("CENTER", front, "LEFT", 32)
    row.name = line(front, "padHead", colors.text)
    row.text = line(front, "padNote", colors.secondary)
    row.value = line(front, "padHead", colors.text)
    row.value:SetPoint("RIGHT", -16)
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

-- One of the three: a class, an item or a sign of ours.
local function writePicture(holder, entry)
    holder.avatar:SetShown(entry.classID ~= nil)
    holder.picture:SetShown(entry.item ~= nil)
    holder.around:SetShown(entry.item ~= nil)
    holder.icon:SetShown(entry.icon ~= nil)
    if entry.classID then
        Theme.setRoundAvatar(holder.avatar, entry.name, entry.color, entry.online)
        addon.Art.setPortrait(holder.avatar, entry.classID)
    elseif entry.item then
        holder.picture:SetTexture(addon.Widgets.itemTexture(entry.item) or 134400)
    elseif entry.icon then
        Theme.setIcon(holder.icon, entry.icon, colors.goldTitle)
    end
end

local function drawRow(row, entry)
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
    sheet.facts, sheet.parts, sheet.rows = {}, {}, {}
    self.gold = Parts.signed(front, "primary", "PAD3", function()
        local entry = self.shown
        if entry and entry.primary then
            entry.primary[2]()
        end
    end)
    self.accept = Parts.signed(front, nil, "PAD1")
    return sheet
end

local function take(pool, index, make)
    pool[index] = pool[index] or make()
    pool[index]:Show()
    return pool[index]
end

local function factRow(front)
    local row = CreateFrame("Frame", nil, front)
    row:SetHeight(factHeight)
    row.name = line(row, "padBody", colors.secondary)
    row.name:SetPoint("LEFT")
    row.value = line(row, "padBody", colors.text)
    Theme.line(row, "BOTTOM", colors.divider)
    return row
end

local function partRow(front)
    local row = CreateFrame("Frame", nil, front)
    row:SetHeight(46)
    row.icon = Theme.icon(row, "quest", 28, colors.goldTitle)
    row.icon:SetPoint("LEFT", 2, 0)
    row.title = line(row, "padBody", colors.text)
    row.text = line(row, "padNote", colors.secondary)
    row.text:SetPoint("TOPLEFT", 42, -25)
    return row
end

local function fit(region, text, room)
    region:SetWidth(room)
    Theme.fitText(region, text or "", region.style, room)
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
    sheet.art:SetWidth(math.floor(self.right * 0.66))
    if data.subject and sheet.subject ~= data.subject then
        sheet.subject = data.subject
        sheet.art:set(data.subject)
    end
    sheet.title:SetTextColor(unpack(data.color or colors.goldBright))
    fit(sheet.title, data.title, width - portrait - 20)
    fit(sheet.text, data.text, width - portrait - 20)
    local y, floor = 136, (sheet:GetHeight() or 0) - Parts.button - 2 * 18
    local facts, parts, rows = 0, 0, 0
    for _, fact in ipairs(data.facts or {}) do
        if y + factHeight <= floor then
            facts = facts + 1
            local row = take(sheet.facts, facts, function()
                return factRow(front)
            end)
            local name = math.floor(width * nameShare)
            row:SetPoint("TOPLEFT", padding, -y)
            row:SetWidth(width)
            row.value:SetPoint("LEFT", name, 0)
            fit(row.name, fact[1], name - 10)
            fit(row.value, fact[2], width - name)
            y = y + factHeight
        end
    end
    for _, part in ipairs(data.parts or {}) do
        if y + 16 + 30 + 46 <= floor then
            parts = parts + 1
            local title = take(sheet.parts, parts, function()
                return line(front, "padHead", colors.goldTitle)
            end)
            title:SetPoint("TOPLEFT", padding, -y - 16)
            fit(title, part[1], width)
            y = y + 46
            for _, item in ipairs(part[2]) do
                if y + 46 <= floor then
                    rows = rows + 1
                    local row = take(sheet.rows, rows, function()
                        return partRow(front)
                    end)
                    row:SetPoint("TOPLEFT", padding, -y)
                    row:SetWidth(width)
                    row.title:SetPoint("LEFT", 42, item[3] and 11 or 0)
                    Theme.setIcon(row.icon, item[1], colors.goldTitle)
                    fit(row.title, item[2], width - 42)
                    fit(row.text, item[3], width - 42)
                    y = y + 46
                end
            end
        end
    end
    for pool, used in pairs({ [sheet.facts] = facts, [sheet.parts] = parts, [sheet.rows] = rows }) do
        for index = used + 1, #pool do
            pool[index]:Hide()
        end
    end
    Parts.writeAnswers(self, entry, padding, -(floor + 18))
end

--- Shows an entry in the sheet: the one where the choice stopped.
function List:tell(entry)
    self.shown, self.focus = entry, entry and entry.key
    writeSheet(self, entry)
    writeFoot(self)
end

--- Draws the list `key` of `names` with its entries; `message` when there are
--- none.
function List:set(names, key, entries, message)
    local width = math.floor(self.pane:GetWidth() or 0)
    self.left = math.floor(width * share)
    self.right = width - self.left - between
    self.bar:SetWidth(self.left)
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
    writeNames(self)
    self.entries = entries
    self.table:set(entries)
    local ui = addon.GamepadPage.ui
    if other and entries[1] and ui and ui.frame then
        -- Another list begins from its first row, also where the two have one in common.
        ui.frame.begin = self.table.rows[1]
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
    self.bar = buildNames(self)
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
    self.count = line(pane, "padNote", colors.secondary)
    self.count:SetPoint("TOPRIGHT", self.table.frame, "BOTTOMRIGHT", 0, -4)
    self.count:SetJustifyH("RIGHT")
    self.empty = addon.PageParts.notice(self.table.frame, "members", 24)
    self.sheet = buildSheet(self)
    return self
end
