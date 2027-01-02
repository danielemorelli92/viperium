local _, addon = ...
local L, Theme, Parts = addon.L, addon.Theme, addon.PadParts
local colors, line = Theme.colors, Parts.line

-- What the player fills in, on the whole screen and without a keyboard: one row for
-- each choice, its name on the left and what is chosen on the right. Left and right
-- change it where it stands, A opens all there is to choose, or the letters for a
-- text. Beside the rows, what comes of them, a word on the chosen one and the
-- golden button, which X presses from anywhere.
--
-- data = { title, text, subject, chapters, chapter, rows, summary, problem, answer,
-- gold }. `problem` is what is wrong now; `answer` is what the golden button said of
-- the choices as they were, and goes away when one of them changes.
-- rows = a list of { title = text }, a name over those that follow, and of rows: {
-- key, name, text, value, color, item, about } with one of
--   choices = generate(menu), a list as those of ChoiceList;
--   set = fn(boolean), value being one: on or off;
--   field = an EditBox, never seen: its text, or its number, which also turns;
--   press = fn(), something else that opens.
-- `turn` = fn(step) is what left and right do, when it is not what follows from
-- those, or false for nothing; `off` is why it cannot be changed now.
-- summary = { title, text } with what PadFacts.lua writes, or nil for choices of
-- which nothing comes, as the options; gold = { caption, run, off }.
local Form = {}
Form.__index = Form
addon.PadForm = Form

local share, between, padding = 0.37, 30, 22
local rowHeight, rowGap, titleHeight, footHeight = 58, 8, 50, 62
-- The room of what is chosen, with the arrows that change it at its two sides.
local valueShare, arrow = 0.56, 30

-- The rows ---------------------------------------------------------------------------

local function pressed(row)
    local data = row.data
    if data.set then
        data.set(not data.value)
    elseif data.field then
        addon.GamepadPage.write(data.field)
    elseif data.press then
        data.press()
    end
end

local function buildRow(self)
    local row = Theme.surface(self.sheet.content, pressed)
    row:SetHeight(rowHeight)
    Theme.roundSurface(row, colors.divider, rowHeight)
    row.hover:SetAlpha(0)
    row.name = line(row, "padHead", colors.secondary)
    row.name:SetPoint("LEFT", 18, 0)
    row.picture = row:CreateTexture(nil, "ARTWORK")
    row.picture:SetSize(36, 36)
    row.picture:SetPoint("LEFT", 8, 0)
    row.around = Theme.pictureEdge(row, row.picture, colors.frame, 36)
    row.text = line(row, "padNote", colors.secondary)
    row.value = line(row, "padHead", colors.text)
    row.value:SetJustifyH("CENTER")
    row.less = line(row, "padHead", colors.goldTitle)
    row.more = line(row, "padHead", colors.goldTitle)
    Theme.setText(row.less, "‹")
    Theme.setText(row.more, "›")
    row.padTold, row.listOver = true, self.panel
    -- The list of ChoiceList.lua, opened by A.
    function row.SetMenuOpen()
        addon.ChoiceList.show(row)
    end
    row:SetScript("OnEnter", function()
        self:tell(row.data)
    end)
    return row
end

local function turner(row, data)
    if data.off then
        return nil
    elseif data.turn ~= nil then
        return data.turn or nil
    elseif data.choices then
        return function(step)
            return addon.ChoiceList.turn(row, step)
        end
    elseif data.set then
        return function()
            data.set(not data.value)
        end
    elseif data.field and data.field:IsNumeric() then
        return function(step)
            addon.Letters.number(data.field, step)
        end
    end
end

local function shownValue(data)
    if data.set then
        return data.value and L.gamepadPage.on or L.gamepadPage.off
    elseif data.field and data.value == nil then
        local text = addon.trim(data.field:GetText() or "")
        return text ~= "" and addon.Widgets.display(text) or L.padForm.empty, text == ""
    end
    return data.value or ""
end

local function verbOf(data)
    local words = L.gamepadPage
    return data.verb
        or data.choices and words.choose
        or data.field and words.write
        or data.set and words.change
end

local function drawRow(row, data, width)
    row.data, row.entry = data, data.key
    row.viperiumChoices = not data.off and data.choices or nil
    row.turn = turner(row, data)
    row.opens = data.press ~= nil or data.field ~= nil
    row.verb = verbOf(data)
    Theme.allow(row, not data.off, data.off)
    row:SetWidth(width)
    row.picture:SetShown(data.item ~= nil)
    row.around:SetShown(data.item ~= nil)
    if data.item then
        row.picture:SetTexture(addon.Widgets.itemTexture(data.item) or 134400)
    end
    local left = data.item and 54 or 18
    local value, empty = shownValue(data)
    local room = value ~= "" and math.floor(width * (data.item and 0.36 or valueShare)) or 0
    row.name:SetPoint("LEFT", left, data.text and 10 or 0)
    row.text:SetPoint("LEFT", left, -12)
    row.text:SetTextColor(unpack(data.textColor or colors.secondary))
    row.name:SetTextColor(unpack(data.off and colors.muted or data.nameColor or colors.secondary))
    addon.PadFacts.fit(row.name, data.name, width - room - left - 12)
    addon.PadFacts.fit(row.text, data.text, width - room - left - 12)
    row.value:SetPoint("RIGHT", -arrow - 6, 0)
    row.value:SetTextColor(
        unpack(
            (data.off or empty) and colors.muted
                or data.color
                or data.value == true and colors.goldBright
                or colors.text
        )
    )
    addon.PadFacts.fit(row.value, value, math.max(1, room - 2 * arrow - 12))
    row.less:SetPoint("LEFT", row, "RIGHT", -room, 1)
    row.more:SetPoint("RIGHT", -14, 1)
    row.less:SetShown(row.turn ~= nil)
    row.more:SetShown(not data.off)
end

-- The names over the rows and the rows, one under the other. Returns the height.
local function drawRows(self, rows, width)
    local y, titles, count = 4, 0, 0
    for _, data in ipairs(rows) do
        if data.title then
            titles = titles + 1
            local title = self.titles[titles] or line(self.sheet.content, "padHead", colors.goldTitle)
            self.titles[titles] = title
            y = y + (y > 4 and 8 or 0)
            title:SetPoint("TOPLEFT", 4, -y - 6)
            addon.PadFacts.fit(title, data.title, width - 8)
            title:Show()
            y = y + titleHeight - 6
        else
            count = count + 1
            self.rows[count] = self.rows[count] or buildRow(self)
            local row = self.rows[count]
            row:SetPoint("TOPLEFT", 0, -y)
            drawRow(row, data, width)
            row:Show()
            y = y + rowHeight + rowGap
        end
    end
    for index = titles + 1, #self.titles do
        self.titles[index]:Hide()
    end
    for index = count + 1, #self.rows do
        self.rows[index]:Hide()
    end
    self.count = count
    return y
end

-- What is chosen, in one line.
local function written(rows)
    local values = {}
    for index, data in ipairs(rows) do
        values[index] = data.title or tostring((shownValue(data)))
    end
    return table.concat(values, "\n")
end

-- What comes of them -----------------------------------------------------------------

--- The words on a row, over the golden button: what it changes, or why it cannot.
function Form:tell(data)
    self.told = data and data.key
    local problem = self.problem
    local text = problem or data and (data.off or data.about) or ""
    if not self.summed then
        -- Nothing comes of these rows: the panel is about the chosen one.
        addon.PadFacts.fit(self.title, data and data.name, (self.panel:GetWidth() or 0) - 2 * padding)
        Theme.setText(self.text, text)
        text = ""
    end
    self.about:SetTextColor(unpack(problem and colors.danger or colors.secondary))
    Theme.setText(self.about, text)
end

local function drawPanel(self, data, width)
    local panel, summary, inner = self.panel, data.summary or {}, width - 2 * padding
    self.summed = data.summary ~= nil
    if self.summed then
        addon.PadFacts.fit(self.title, summary.title or "", inner)
        Theme.setText(self.text, summary.text or "")
    end
    self.text:SetWidth(inner)
    self.about:SetWidth(inner)
    self.gold:SetShown(data.gold ~= nil)
    if data.gold then
        local caption, run, off = unpack(data.gold, 1, 3)
        self.onGold = run
        Parts.write(self.core.platform, self.gold, caption)
        Theme.fitText(self.gold.label, caption, "padHead", inner - Parts.picture - 46)
        self.gold:SetWidth(inner)
        Theme.allow(self.gold, not off, off)
    end
    self.about:SetPoint("BOTTOMLEFT", padding, data.gold and footHeight + 14 or padding)
    self.problem = data.problem or self.asked == self.written and data.answer or nil
    local told = self.rows[1] and self.rows[1].data
    for index = 1, self.count do
        told = self.rows[index].entry == self.told and self.rows[index].data or told
    end
    self:tell(told)
    local y = padding + 30
    if summary.text and summary.text ~= "" then
        y = y + math.ceil(self.text:GetStringHeight() or 18) + 10
    end
    local floor = (panel:GetHeight() or 0) - (data.gold and footHeight or 0) - 100
    self.facts:write(summary, padding, y, inner, floor)
end

function Form:draw(data)
    local sheet = self.sheet
    sheet:measure()
    if not sheet.width then
        return
    end
    local top = sheet:head({ title = data.title, text = data.text, subject = data.subject })
    sheet.chapters:set(data.chapters or {}, data.chapter)
    sheet:place(top)
    local side = math.floor(sheet.width * share)
    sheet.scroll:SetPoint("BOTTOMRIGHT", 6 - side - between, 12)
    local width = sheet.width - side - between
    sheet:sized(width, drawRows(self, data.rows, width))
    self.written = written(data.rows)
    self.panel:SetPoint("TOPLEFT", sheet.pane, "TOPRIGHT", -side, -top)
    drawPanel(self, data, side)
end

--- The form is open from its top, with the choice on the row `key`.
function Form:begin(key)
    self.sheet:top()
    for index = 1, self.count or 0 do
        local row = self.rows[index]
        if row.entry == key or not key and index == 1 then
            self.root.begin = row
            self:tell(row.data)
            return
        end
    end
end

-- The pieces that the pages share ----------------------------------------------------

--- A text or a number that is never seen: the letters write it, and `changed` hears
--- of it at once. { limit, title, notes, step } as the fields of the mouse have.
function Form.field(parent, options, changed)
    local field = CreateFrame("EditBox", nil, parent)
    field:SetAutoFocus(false)
    field:SetNumeric(options.numeric == true)
    field.letterLimit, field.letterTitle = options.limit, options.title
    field.notes, field.step, field.wrote = options.notes, options.step, changed
    field:Hide()
    return field
end

--- The words of a new form that was left before it was sent come back when it is
--- opened again, for who wrote them one letter at a time. Called before `owner`
--- empties its `fields`; `fresh` is false for something that is being changed, and
--- `subject` is what the words are about, where it can be another. Returns them by
--- the name of the field, none when there is nothing to bring back.
function Form.unsent(owner, fields, fresh, subject)
    local open = owner.unsent
    if open then
        owner.words = { subject = open.subject }
        for name, field in pairs(fields) do
            local text = addon.trim(field:GetText() or "")
            owner.words[name] = text ~= "" and text or nil
        end
    end
    owner.unsent = fresh and { subject = subject } or nil
    local words = fresh and owner.words
    return words and words.subject == subject and words or {}
end

--- What was written has been sent, or is not wanted any more.
function Form.sent(owner)
    owner.unsent, owner.words = nil, nil
end

--- Puts back the words that Form.unsent returned.
function Form.bringBack(fields, words)
    for name, field in pairs(fields) do
        if words[name] then
            field:SetText(words[name])
        end
    end
end

--- The list of a few captions: { { value, caption } }, or { title = caption }.
function Form.list(values, chosen, pick)
    return function(_, menu)
        menu:SetScrollMode(235)
        for _, entry in ipairs(values) do
            if entry.title then
                menu:CreateTitle(entry.title)
            else
                menu:CreateRadio(entry[2], function(value)
                    return value == chosen()
                end, pick, entry[1])
            end
        end
    end
end

local quarter, hour = 15, 60

--- The day of a field of DatePicker.lua, one at a time, and the month of `dates`
--- for those far away.
function Form.dayRow(field, at, dates)
    local Date, Words = addon.CalendarDate, addon.CalendarWords
    local today = Date.midnight(Date.toRome(at))
    return {
        key = "day",
        name = L.calendarDay,
        value = Words.sentence(Words.shortDate(field.civilDay, at)),
        turn = function(step)
            local day = field.civilDay + step * Date.day
            if day >= today then
                field:pick(day)
            end
        end,
        press = function()
            dates:open(field)
        end,
        verb = L.gamepadPage.choose,
        about = L.padForm.dayAbout,
    }
end

--- Its hour, a quarter at a time; the list has the whole ones.
function Form.hourRow(field, changed)
    local values = {}
    local function now()
        return field.hour * hour + field.minute
    end
    local function set(minutes)
        field.hour, field.minute, field.original = math.floor(minutes / hour), minutes % hour, nil
        field:refresh()
        changed()
    end
    for index = 0, 23 do
        values[index + 1] = { index * hour, ("%02d:00"):format(index) }
    end
    return {
        key = "hour",
        name = L.dateHour,
        value = ("%02d:%02d"):format(field.hour, field.minute),
        turn = function(step)
            -- From between two quarters to the nearer one on that side.
            local at = now() / quarter
            local wanted = (step > 0 and math.floor(at) or math.ceil(at)) + step
            set(math.max(0, math.min(24 * hour - quarter, wanted * quarter)))
        end,
        choices = Form.list(values, now, set),
        about = L.padForm.hourAbout,
    }
end

--- A level asked of who joins: nothing is written for none.
function Form.levelRow(field, key, name, changed)
    local value = tonumber(field:GetText()) or 0
    return {
        key = key,
        name = name,
        value = value > 0 and tostring(value) or L.padForm.noLevel,
        field = field,
        turn = function(step)
            local level = math.max(0, math.min(60, value + step))
            field:SetText(level > 0 and tostring(level) or "")
            changed()
        end,
    }
end

--- What opens over a page from the mouse, as large as the rest of the page here.
function Form.over(parent, pane)
    if not parent.padOver then
        local holder = CreateFrame("Frame", nil, parent)
        holder:SetAllPoints()
        holder:SetScale(addon.GamepadStage.zoom)
        holder.solid = true
        parent.padOver = holder
    end
    if pane then
        pane:SetParent(parent.padOver)
        pane:ClearAllPoints()
        pane:SetAllPoints(parent.padOver)
        pane:SetFrameStrata("FULLSCREEN_DIALOG")
    end
    return parent.padOver
end

--- `parent` holds the page, which begins under `heading` of the window `frame`.
function Form.new(core, parent, frame, heading, onChapter)
    local self = setmetatable({ core = core, root = frame, rows = {}, titles = {}, count = 0 }, Form)
    local sheet = addon.PadSheet.new(core, parent, heading, onChapter or function() end, function()
        return false
    end)
    self.sheet, self.pane = sheet, sheet.pane
    sheet.pane:SetPoint("BOTTOMRIGHT")
    sheet.art:SetFrameLevel((frame:GetFrameLevel() or 1) + 1)
    sheet.art:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, addon.GamepadStage.top)
    sheet.zoom = 1
    sheet.content:SetScale(1)
    sheet.content:SetPoint("TOPLEFT", 6, 0)
    sheet:answer(nil)
    local panel = CreateFrame("Frame", nil, sheet.pane)
    panel:SetPoint("BOTTOMRIGHT", 0, 12)
    Theme.roundGround(panel, colors.surface)
    self.panel = panel
    self.title = line(panel, "padHead", colors.goldTitle)
    self.title:SetPoint("TOPLEFT", padding, -padding + 4)
    self.text = line(panel, "padBody", colors.text)
    self.text:SetPoint("TOPLEFT", padding, -padding - 26)
    self.about = line(panel, "padNote", colors.secondary)
    for _, region in ipairs({ self.text, self.about }) do
        region:SetWordWrap(true)
        region:SetSpacing(3)
    end
    self.facts = addon.PadFacts.new(panel)
    self.gold = Parts.signed(panel, "primary", "PAD3", function()
        self.asked = self.written
        self.onGold()
    end)
    self.gold:SetPoint("BOTTOMLEFT", padding, padding - 6)
    self.gold.inSight = true
    return self
end
