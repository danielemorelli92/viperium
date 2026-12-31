local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, Wire = Theme.colors, addon.RecruitWire
-- Reclutamento › Testi: the five texts, the four phrases and the waits. Nothing is
-- sent to the guild before Salva. Who changed what is in its own tab, Modifiche.
local View = {}
View.__index = View
addon.RecruitTextsView = View

-- The least height of a field, and the room between two of them.
local FIELD, GAP = 46, 14
local phraseTitles = { h = "handover", g = "guildNote", b = "welcomeGuild", d = "welcomeWhisper" }

local function line(parent, style, color)
    local text = Theme.text(parent, style, color)
    text:SetWordWrap(false)
    return text
end

local function field(self, changed)
    local box = CreateFrame("Frame", nil, self.scroll.content)
    box:SetHeight(FIELD)
    Theme.rectangle(box, colors.well):SetAllPoints()
    box.edges = Theme.outline(box, colors.wellEdge)
    local input = CreateFrame("EditBox", nil, box)
    input:SetPoint("TOPLEFT", 9, -6)
    input:SetPoint("BOTTOMRIGHT", -9, 4)
    input:SetMultiLine(true)
    input:SetAutoFocus(false)
    input:SetMaxLetters(Wire.maxText)
    Theme.limitBytes(input, Wire.maxText)
    input:SetFontObject(Theme.fontObject("body") or "GameFontHighlight")
    input:SetTextColor(unpack(colors.text))
    input:SetScript("OnEscapePressed", input.ClearFocus)
    -- One line in the chat: Enter leaves the field.
    input:SetScript("OnEnterPressed", input.ClearFocus)
    input:SetScript("OnTextChanged", changed)
    box:EnableMouse(true)
    box:SetScript("OnMouseDown", function()
        input:SetFocus()
    end)
    box.input = input
    return box
end

function View.new(core, parent, say)
    local self = setmetatable({ core = core, say = say, rows = {}, draft = {} }, View)
    self.scroll = Widgets.scrollFrame(parent)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT")
    self.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    local content, texts = self.scroll.content, L.recruit
    self.who = line(content, "meta", colors.muted)
    self.who:SetText(texts.textsWho)
    self.titles = {}
    for _, key in ipairs({ "waits", "texts", "handover", "guildNote", "welcomeGuild", "welcomeWhisper" }) do
        self.titles[key] = Theme.section(content, texts[key])
    end
    -- What the numbers beside the texts are, at the end of each title.
    self.lengths = {}
    for _, key in ipairs({ "texts", "handover", "guildNote", "welcomeGuild", "welcomeWhisper" }) do
        self.lengths[key] = line(content, "meta", colors.muted)
        self.lengths[key]:SetJustifyH("RIGHT")
        self.lengths[key]:SetText(texts.lengthTitle)
    end
    self.about = line(content, "meta", colors.muted)
    self.about:SetText(texts.textsAbout .. " · " .. texts.placeholders)
    self.steps = {}
    for index, key in ipairs({ "city", "other" }) do
        local caption = line(content, "body", colors.text)
        caption:SetText(texts[key])
        local stepper = Theme.stepper(content, function(delta)
            local waits = Wire.waits(self:value("w"))
            waits[key] = math.max(1, math.min(60, waits[key] + delta))
            self.draft.w = waits.city .. "." .. waits.other
            self:refresh()
        end, 124)
        self.steps[index] = { key = key, caption = caption, stepper = stepper }
    end
    for version = 1, Wire.versions do
        local key = tostring(version)
        local row = { key = key }
        row.number = line(content, "bar", colors.goldTitle)
        row.number:SetText(key)
        row.box = field(self, function()
            self:typed(row)
        end)
        row.size = line(content, "meta", colors.muted)
        row.size:SetJustifyH("RIGHT")
        row.remove = Theme.actionButton(content, "secondary", texts.remove, 62, function()
            self.draft[key], row.adding = "", nil
            self:load()
        end, 26)
        self.rows[version] = row
    end
    self.add = Theme.actionButton(content, "secondary", texts.add, 160, function()
        for _, row in ipairs(self.rows) do
            if self:value(row.key) == "" and not row.adding then
                row.adding = true
                self:load()
                row.box.input:SetFocus()
                return
            end
        end
    end, 28)
    self.phrases = {}
    for index, key in ipairs({ "h", "g", "b", "d" }) do
        local row = { key = key, title = phraseTitles[key] }
        row.box = field(self, function()
            self:typed(row)
        end)
        row.size = line(content, "meta", colors.muted)
        row.size:SetJustifyH("RIGHT")
        self.phrases[index] = row
    end
    self.save = Theme.actionButton(content, "primary", texts.save, 110, function()
        local status = core.recruiting:save(self.draft)
        if status == "recruitSaved" or status == "recruitUnchanged" then
            self:forget()
        end
        say(status)
    end, 30)
    self.cancel = Theme.actionButton(content, "secondary", texts.cancel, 110, function()
        self:forget()
    end, 30)
    -- Says how tall a text is in its field.
    self.measure = Theme.text(content, "body", colors.text)
    self.measure:SetWordWrap(true)
    self.measure:Hide()
    self.scroll:HookScript("OnSizeChanged", function()
        if self.scroll:IsVisible() then
            self:arrange()
        end
    end)
    return self
end

--- What a key would be when saved now.
function View:value(key)
    return self.draft[key] or self.core.recruiting:entry(key).text
end

function View:forget()
    self.draft = {}
    for _, row in ipairs(self.rows) do
        row.adding = nil
        row.box.input:ClearFocus()
    end
    self:load()
end

function View:typed(row)
    if self.loading then
        return
    end
    -- One line on the wire: a pasted text may hold more.
    self.draft[row.key] = (row.box.input:GetText() or ""):gsub("%s*[\r\n]+%s*", " ")
    if self.draft[row.key] == self.core.recruiting:entry(row.key).text then
        self.draft[row.key] = nil
    end
    self:refresh()
end

--- Writes the texts in the fields; after it only the player does.
function View:load()
    self.loading = true
    for _, list in ipairs({ self.rows, self.phrases }) do
        for _, row in ipairs(list) do
            if row.box.input:GetText() ~= self:value(row.key) then
                row.box.input:SetText(self:value(row.key))
            end
        end
    end
    self.loading = nil
    self.stamp = select(2, self.core.recruiting:stamp())
    self:refresh()
end

function View:refresh()
    local core, texts = self.core, L.recruit
    local service = core.recruiting
    -- Another of them saved meanwhile: the fields that nobody is writing follow.
    if self.stamp ~= select(2, service:stamp()) then
        self:load()
        return
    end
    local waits = Wire.waits(self:value("w"))
    local leads = core.policy:displayAdjusts()
    for _, step in ipairs(self.steps) do
        Theme.setStepper(step.stepper, waits[step.key], leads and 1 or 60, leads and 60 or 1)
        Theme.setText(step.stepper.value, texts.minutes:format(waits[step.key]))
    end
    local count = 0
    for _, row in ipairs(self.rows) do
        local text = self:value(row.key)
        row.shown = text ~= "" or row.adding or row.box.input:HasFocus()
        count = count + (text ~= "" and 1 or 0)
    end
    for _, list in ipairs({ self.rows, self.phrases }) do
        for _, row in ipairs(list) do
            local size = service:length(addon.trim(self:value(row.key)))
            Theme.setText(row.size, texts.length:format(size))
            row.size:SetTextColor(unpack(size > Wire.maxText and colors.dangerText or colors.muted))
        end
    end
    Theme.setText(self.titles.texts.label, texts.texts:format(count))
    local changed = next(self.draft) ~= nil
    Theme.allow(self.save, changed, L.why.unchanged)
    Theme.allow(self.cancel, changed, L.why.unchanged)
    self:arrange()
end

-- A field as tall as its text, never less than `least`.
function View:fit(row, width, least)
    self.measure:SetWidth(math.max(1, width - 18))
    self.measure:SetText(self:value(row.key))
    row.box:SetWidth(width)
    row.box:SetHeight(math.max(least, math.ceil(self.measure:GetStringHeight() or 0) + 14))
end

function View:arrange()
    local width = self.scroll:GetWidth() or 0
    if width <= 0 then
        return
    end
    local content = self.scroll.content
    content:SetWidth(width)
    local function put(region, x, y, size)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
        if size then
            region:SetWidth(size)
        end
    end
    put(self.who, 0, 2, width)
    local y = 24
    put(self.titles.waits, 0, y, width)
    y = y + 38
    local x = 0
    for _, step in ipairs(self.steps) do
        put(step.caption, x, y + 7)
        local wide = math.ceil(Theme.textWidth(step.caption, 7)) + 12
        put(step.stepper, x + wide, y)
        x = x + wide + 124 + 32
    end
    y = y + 46
    put(self.titles.texts, 0, y, width)
    put(self.lengths.texts, width - 108, y + 7, 108)
    put(self.about, 0, y + 34, width)
    y = y + 56
    local hidden = 0
    for _, row in ipairs(self.rows) do
        for _, region in ipairs({ row.number, row.box, row.size, row.remove }) do
            region:SetShown(row.shown)
        end
        if row.shown then
            put(row.number, 2, y + 14)
            self:fit(row, width - 26 - 116, FIELD)
            put(row.box, 26, y)
            put(row.size, width - 108, y + 1, 108)
            put(row.remove, width - 62, y + 19)
            y = y + row.box:GetHeight() + GAP
        else
            hidden = hidden + 1
        end
    end
    self.add:SetShown(hidden > 0)
    if hidden > 0 then
        put(self.add, 26, y)
        y = y + 42
    end
    for _, row in ipairs(self.phrases) do
        local key = row.title
        put(self.titles[key], 0, y, width)
        put(self.lengths[key], width - 108, y + 7, 108)
        self:fit(row, width - 116, (row.key == "h" or row.key == "b") and 30 or FIELD)
        put(row.box, 0, y + 38)
        put(row.size, width - 108, y + 45, 108)
        y = y + 38 + row.box:GetHeight() + GAP
    end
    put(self.save, width - 110, y)
    put(self.cancel, width - 228, y)
    y = y + 44
    Widgets.fitScroll(self.scroll, y + 10)
end
