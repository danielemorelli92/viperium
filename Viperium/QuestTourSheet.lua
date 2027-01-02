local _, addon = ...
-- The parts the window of a round is made of: a face, a line of text, a bar, a
-- row in its box. They are made once and used again at every drawing: between
-- `start` and `finish` the ones asked for are shown, the others put away.
local Theme, Widgets = addon.Theme, addon.Widgets
local colors = Theme.colors
local Sheet = {}
Sheet.__index = Sheet
addon.QuestTourSheet = Sheet

local QUEST = "Interface\\GossipFrame\\AvailableQuestIcon"
local KILL = "Interface\\Icons\\Ability_DualWield"

function Sheet.new(frame)
    return setmetatable({ frame = frame, pools = {}, used = {} }, Sheet)
end

function Sheet:start()
    self.used = {}
end

-- The next one of a kind, made by `build` when there is none left.
function Sheet:take(kind, build)
    local pool = self.pools[kind] or {}
    self.pools[kind] = pool
    local index = (self.used[kind] or 0) + 1
    self.used[kind] = index
    pool[index] = pool[index] or build(self.frame)
    pool[index]:Show()
    return pool[index]
end

-- Puts back the last one of a kind: there was no room for it.
function Sheet:back(kind)
    self.used[kind] = self.used[kind] - 1
end

--- The first button among the rows, nil when none asks anything.
function Sheet:answer()
    for index = 1, self.used.row or 0 do
        local control = self.pools.row[index].buttons[1]
        if control and control:IsShown() then
            return control
        end
    end
end

function Sheet:finish()
    for kind, pool in pairs(self.pools) do
        for index = (self.used[kind] or 0) + 1, #pool do
            pool[index]:Hide()
        end
    end
end

-- Writes wrapped text; returns the height it takes.
local function write(region, parent, x, y, width, text, color)
    region:SetWidth(width)
    Theme.setText(region, text)
    region:SetTextColor(unpack(color))
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    return math.max(13, math.ceil(region:GetStringHeight() or 0))
end

--- A text in `style`, over more lines when it is long; returns where it ends.
function Sheet:text(x, y, width, text, style, color)
    local region = self:take("text" .. style, function(frame)
        local made = Theme.text(frame, style, colors.text)
        made:SetJustifyH("LEFT")
        made:SetWordWrap(true)
        return made
    end)
    return y + write(region, self.frame, x, y, width, text, color or colors.text)
end

--- A word in gold and what follows it on the same line, cut when it is long.
function Sheet:pair(x, y, width, lead, text, color)
    local line = self:take("pair", function(frame)
        local made = CreateFrame("Frame", nil, frame)
        made:SetHeight(18)
        made.lead = Theme.text(made, "meta", colors.goldTitle)
        made.lead:SetPoint("LEFT")
        made.text = Theme.text(made, "meta", colors.secondary)
        made.text:SetPoint("LEFT", made.lead, "RIGHT", 7, 0)
        made.text:SetJustifyH("LEFT")
        made.text:SetWordWrap(false)
        return made
    end)
    line:ClearAllPoints()
    line:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, -y)
    line:SetWidth(width)
    Theme.setText(line.lead, lead)
    line.text:SetTextColor(unpack(color or colors.secondary))
    local room = math.max(20, width - math.ceil(Theme.textWidth(line.lead, 6)) - 7)
    line.text:SetWidth(room)
    Theme.fitText(line.text, text, "meta", room)
    return y + 18
end

-- Faces ---------------------------------------------------------------------------

-- Seconds the client has to load a figure before the picture takes its place.
Sheet.patience = 2
-- How far a figure is turned from the front, in radians.
Sheet.facing = 0.4

-- Whether the client has the figure: some say it with the event, some only when asked.
local function loaded(face)
    local model = face.model
    if not face.ready and type(model.GetModelFileID) == "function" then
        local ok, file = pcall(model.GetModelFileID, model)
        face.ready = ok and type(file) == "number" and file > 0
    end
    return face.ready
end

-- A little to the side: wings, tail and arms are told apart.
local function turn(model)
    if type(model.SetFacing) == "function" then
        pcall(model.SetFacing, model, Sheet.facing)
    end
end

-- The figure of a creature, drawn by the client on the bare ground of the face: no
-- picture shows through it. The picture comes back when the client has no figure.
local function figure(face, npc)
    if not npc or face.refused then
        if face.model then
            face.model:Hide()
        end
        face.npc = nil
        face.icon:Show()
        return
    end
    if not face.model then
        local ok, model = pcall(CreateFrame, "PlayerModel", nil, face)
        if not ok or type(model) ~= "table" or type(model.SetCreature) ~= "function" then
            face.refused = true
            face.icon:Show()
            return
        end
        Theme.inside(model, face, face:GetHeight())
        face.model = model
        if model:HasScript("OnModelLoaded") then
            model:SetScript("OnModelLoaded", function()
                if face.npc then
                    face.ready = true
                    turn(model)
                    face.icon:Hide()
                end
            end)
        end
        model:SetScript("OnUpdate", function(_, elapsed)
            if face.waited then
                face.waited = face.waited + elapsed
                if loaded(face) then
                    face.waited = nil
                    face.icon:Hide()
                elseif face.waited >= Sheet.patience then
                    face.waited = nil
                    face.icon:Show()
                end
            end
        end)
    end
    face.model:Show()
    if face.npc ~= npc then
        face.npc, face.ready, face.waited = npc, false, 0
        face.icon:Hide()
        -- The one before must not stay under the name of this one while it loads.
        if type(face.model.ClearModel) == "function" then
            pcall(face.model.ClearModel, face.model)
        end
        if not pcall(face.model.SetCreature, face.model, npc) then
            face.refused, face.npc, face.waited = true, nil, nil
            face.model:Hide()
            face.icon:Show()
        else
            turn(face.model)
        end
    else
        face.icon:SetShown(not face.waited and not loaded(face))
    end
end

local function newFace(parent, size)
    local face = CreateFrame("Frame", nil, parent)
    face:SetSize(size, size)
    Theme.roundBox(face, colors.surface, size > 40 and colors.gold or colors.dividerStrong, size, "OVERLAY")
    -- Light from below, as on a floor: a dark figure stands out.
    face.floor = face:CreateTexture(nil, "BACKGROUND", nil, 1)
    Theme.inside(face.floor, face, size)
    Theme.gradient(face.floor, colors.emerald, colors.track)
    Widgets.itemIcon(face, size - 4, 2)
    face.icon = face.itemIcon
    face.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    -- The level on its own ground, over the figure.
    face.plate = CreateFrame("Frame", nil, face)
    face.plate:SetFrameLevel((face:GetFrameLevel() or 0) + 4)
    face.plate:SetHeight(16)
    face.plate:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -4, 4)
    Theme.roundBox(face.plate, colors.track, colors.wellEdge, 16)
    face.label = Theme.text(face.plate, "badge", colors.text, "OVERLAY")
    face.label:SetPoint("CENTER")
    return face
end

-- `subject` = { item?, npc?, sign?, level?, elite? }: the figure of the creature, or the
-- item or a sign when there is none.
local function setFace(face, subject)
    Widgets.setItem(face, subject.item)
    if not subject.item then
        face.icon:SetTexture(subject.sign or subject.npc and KILL or QUEST)
    end
    figure(face, subject.npc)
    face.floor:SetShown(face.npc ~= nil)
    -- A small one has no room for the level: its row says it.
    local level = (face:GetWidth() or 0) >= 60 and subject.level
    face.plate:SetShown(level ~= nil and level ~= false)
    if level then
        Theme.setText(face.label, subject.elite and level .. "+" or level)
        face.label:SetTextColor(unpack(subject.elite and colors.goldBright or colors.text))
        face.plate:SetWidth(math.ceil(Theme.textWidth(face.label, 6)) + 10)
    end
end

function Sheet:face(x, y, size, subject)
    local face = self:take("face" .. size, function(frame)
        return newFace(frame, size)
    end)
    face:ClearAllPoints()
    face:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, -y)
    setFace(face, subject)
    return y + size
end

--- The picture of `aim` alone, before a line of text: returns the room it takes.
function Sheet:mark(x, y, item)
    local mark = self:take("mark", function(frame)
        local made = CreateFrame("Frame", nil, frame)
        made:SetSize(14, 14)
        Widgets.itemIcon(made, 14, 0)
        made.itemIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        return made
    end)
    mark:ClearAllPoints()
    mark:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, -y)
    Widgets.setItem(mark, item)
    if not item then
        mark.itemIcon:SetTexture(KILL)
    end
    mark.itemIcon:Show()
    return 19
end

--- What is wanted of the enemies, a small picture and a few words: `item` is what they
--- must leave, in a golden box; nil when it is enough to kill them.
function Sheet:aim(x, y, width, item, text)
    local line = self:take("aim", function(frame)
        local made = CreateFrame("Frame", nil, frame)
        Theme.roundBox(made, colors.surface, colors.dividerStrong)
        made.gilt = Theme.roundLine(made, colors.gold, nil, "ARTWORK")
        Widgets.itemIcon(made, 16, 4)
        made.itemIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        made.text = Theme.text(made, "meta", colors.text)
        made.text:SetJustifyH("LEFT")
        made.text:SetWordWrap(true)
        return made
    end)
    line:ClearAllPoints()
    line:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, -y)
    Widgets.setItem(line, item)
    if not item then
        line.itemIcon:SetTexture(KILL)
    end
    line.itemIcon:Show()
    Theme.showOutline(line.gilt, item ~= nil)
    line.text:SetWidth(0)
    Theme.setText(line.text, text)
    -- As wide as its words, over more lines in a narrow window.
    local room = math.min(width - 35, math.ceil(Theme.textWidth(line.text, 6)) + 2)
    local height = math.max(24, write(line.text, line, 27, 5, room, text, colors.text) + 10)
    line:SetSize(room + 35, height)
    return y + height
end

-- Bars and quests -------------------------------------------------------------------

--- How many out of how many, inside the bar, and a few words after it.
function Sheet:bar(x, y, width, have, need, note)
    local bar = self:take("bar", function(frame)
        local made = Theme.progress(frame, 18, colors.success)
        Theme.gradient(made.fill, colors.emerald, colors.success)
        made.label = Theme.text(made, "label", colors.text, "OVERLAY")
        made.label:SetPoint("CENTER")
        made.label:SetJustifyH("CENTER")
        return made
    end)
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, -y)
    bar:SetWidth(width)
    Theme.setProgress(bar, have / math.max(1, need), width)
    local count = ("%d / %d"):format(have, need)
    bar.label:SetWidth(width - 8)
    Theme.fitText(bar.label, note and count .. " · " .. note or count, "label", width - 8)
    return y + 18
end

--- A thin line across, between what to do and what comes after.
function Sheet:rule(x, y, width)
    local line = self:take("rule", function(frame)
        local made = CreateFrame("Frame", nil, frame)
        made:SetHeight(1)
        Theme.line(made, "TOP", colors.dividerStrong)
        return made
    end)
    line:ClearAllPoints()
    line:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, -y)
    line:SetWidth(width)
    return y + 1
end

local function newQuest(parent)
    local line = CreateFrame("Frame", nil, parent)
    line.sign = line:CreateTexture(nil, "ARTWORK")
    line.sign:SetSize(15, 15)
    line.sign:SetPoint("TOPLEFT", -2, 1)
    line.sign:SetTexture(QUEST)
    line.text = Theme.text(line, "meta", colors.goldTitle)
    line.text:SetJustifyH("LEFT")
    line.text:SetWordWrap(true)
    return line
end

local function setQuest(line, parent, x, y, width, name)
    line:ClearAllPoints()
    line:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    local text = addon.L.tours.quest:format(Widgets.display(name))
    local height = write(line.text, line, 16, 0, width - 16, text, colors.goldTitle)
    line:SetSize(width, height)
    return height
end

--- "Missione: …", with the sign of the quests in front.
function Sheet:quest(x, y, width, name)
    return y + setQuest(self:take("quest", newQuest), self.frame, x, y, width, name)
end

-- Rows ----------------------------------------------------------------------------

local ICON, EDGE = 32, 8

local function newRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    Theme.roundBox(row, colors.surface, colors.divider)
    row.face = newFace(row, ICON)
    row.title = Theme.text(row, "body", colors.text)
    row.note = Theme.text(row, "meta", colors.muted)
    for _, text in ipairs({ row.title, row.note }) do
        text:SetJustifyH("LEFT")
        text:SetWordWrap(true)
    end
    row.quest = newQuest(row)
    row.count = Theme.text(row, "body", colors.successText)
    row.count:SetJustifyH("RIGHT")
    row.count:SetPoint("TOPRIGHT", row, "TOPRIGHT", -EDGE - 1, -EDGE - 1)
    row.aside = Theme.text(row, "label", colors.muted)
    row.aside:SetJustifyH("RIGHT")
    row.aside:SetPoint("TOPRIGHT", row.count, "BOTTOMRIGHT", 0, -2)
    row.buttons = {}
    return row
end

--- A box with one thing: { subject, title, note?, quest?, count?, aside?, buttons? =
--- { { text, tip, gold?, action } } }. Returns where it ends.
function Sheet:row(x, y, width, data)
    local row = self:take("row", newRow)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, -y)
    row.face:ClearAllPoints()
    row.face:SetPoint("TOPLEFT", EDGE, -EDGE)
    setFace(row.face, data.subject)
    Theme.setText(row.count, data.count or "")
    Theme.setText(row.aside, data.aside or "")
    local right = math.max(Theme.textWidth(row.count, 7), Theme.textWidth(row.aside, 6))
    right = right > 0 and math.ceil(right) + 8 or 0
    local left = EDGE + ICON + 9
    local room = width - left - EDGE - right
    local bottom = EDGE - 1
    bottom = bottom + write(row.title, row, left, bottom, room, data.title, data.color or colors.text)
    row.note:SetShown(data.note ~= nil)
    if data.note then
        bottom = bottom + 2 + write(row.note, row, left, bottom + 2, room, data.note, colors.muted)
    end
    row.quest:SetShown(data.quest ~= nil)
    if data.quest then
        bottom = bottom + 4 + setQuest(row.quest, row, left, bottom + 4, width - left - EDGE, data.quest)
    end
    bottom = math.max(bottom, EDGE + ICON)
    local buttons = data.buttons or {}
    for index = 1, math.max(#buttons, #row.buttons) do
        local wanted, control = buttons[index], row.buttons[index]
        if wanted and not control then
            control = Theme.button(row, "", 80, 24, function(button)
                button.run()
            end, true)
            row.buttons[index] = control
        end
        control:SetShown(wanted ~= nil)
        if wanted then
            local each = (width - 2 * EDGE - 6 * (#buttons - 1)) / #buttons
            control.run = wanted.action
            control:SetWidth(each)
            control:ClearAllPoints()
            control:SetPoint("TOPLEFT", EDGE + (index - 1) * (each + 6), -(bottom + 8))
            Theme.styleButton(control, wanted.gold and "primary" or "secondary", true)
            Theme.buttonFont(control, Theme.fitText(control.label, wanted.text, "meta", each - 10))
            Theme.hint(control, wanted.text, { wanted.tip })
        end
    end
    if buttons[1] then
        bottom = bottom + 32
    end
    row:SetSize(width, bottom + EDGE - 1)
    return y + bottom + EDGE - 1
end

--- A danger, in its own color.
function Sheet:warning(x, y, width, text)
    local box = self:take("warning", function(frame)
        local made = CreateFrame("Frame", nil, frame)
        Theme.roundBox(made, { 0.17, 0.11, 0.085, 1 }, colors.danger)
        made.sign = Theme.text(made, "rail", colors.dangerText)
        made.sign:SetPoint("TOPLEFT", 11, -5)
        Theme.setText(made.sign, "!")
        made.text = Theme.text(made, "meta", colors.text)
        made.text:SetJustifyH("LEFT")
        made.text:SetWordWrap(true)
        return made
    end)
    box:ClearAllPoints()
    box:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, -y)
    local height = write(box.text, box, 24, 7, width - 32, text, colors.text)
    box:SetSize(width, height + 14)
    return y + height + 14
end

--- A step with its number.
function Sheet:step(x, y, width, number, text)
    local line = self:take("step", function(frame)
        local made = CreateFrame("Frame", nil, frame)
        made.number = Theme.text(made, "meta", colors.goldTitle)
        made.number:SetPoint("TOPLEFT")
        made.text = Theme.text(made, "meta", colors.text)
        made.text:SetJustifyH("LEFT")
        made.text:SetWordWrap(true)
        return made
    end)
    line:ClearAllPoints()
    line:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, -y)
    Theme.setText(line.number, tostring(number))
    local height = write(line.text, line, 15, 0, width - 15, text, colors.text)
    line:SetSize(width, height)
    return y + height
end

--- A button that belongs to the window goes at the right end of its last line.
function Sheet:foot(x, y, width, control)
    control:ClearAllPoints()
    control:SetPoint("TOPRIGHT", self.frame, "TOPLEFT", x + width, -y)
    control:SetSize(76, 24)
    Theme.styleButton(control, "secondary", true)
    Theme.buttonFont(control, "meta")
    control:Show()
    return y + 24
end
