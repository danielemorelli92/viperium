local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors

-- "Professioni da imparare": the professions a character has not learned yet,
-- what each one gives and who teaches it nearby. It stands under the cards
-- of the known professions, and fills the page of a new character.
local Learning = {}
Learning.__index = Learning
addon.ProfessionLearning = Learning

local rowHeight, headingHeight, gap = 78, 32, 8
local mains = { 186, 182, 393, 164, 165, 197, 171, 202, 333 }
local secondaries = { 185, 356, 129 }

-- The gathering or crafting profession that feeds, or uses, the known one.
local partners = {
    [164] = 186,
    [202] = 186,
    [186] = 164,
    [171] = 182,
    [182] = 171,
    [165] = 393,
    [393] = 165,
    [197] = 333,
    [333] = 197,
}

-- The first pair by class, for the armor it wears: plate and mail from
-- Mining, leather from Skinning, cloth from what everybody finds.
local plate, leather, cloth = { 186, 164 }, { 393, 165 }, { 197, 333 }
local pairsByClass = {
    [1] = plate,
    [2] = plate,
    [3] = leather,
    [4] = leather,
    [5] = cloth,
    [7] = leather,
    [8] = cloth,
    [9] = cloth,
    [11] = leather,
}

--- The professions to learn, as { main = rows, secondary = rows }, or nil
--- until `professions` (ProfileReader.professions) are read. The advised ones come
--- first; two main professions leave none to learn.
function Learning.missing(professions, class, capital)
    local values = professions and professions.values
    if type(values) ~= "table" then
        return nil
    end
    local known, first, count = {}, nil, 0
    for _, row in ipairs(values) do
        known[row.id] = true
    end
    for _, id in ipairs(mains) do
        if known[id] then
            first, count = first or id, count + 1
        end
    end
    local advised = {}
    if first then
        advised[partners[first]] = true
    else
        for _, id in ipairs(pairsByClass[class] or {}) do
            advised[id] = true
        end
    end
    local function row(id)
        local trainer = addon.ProfessionAdvice.recipeTrainer(id, 1, nil, capital)
        return { id = id, advised = advised[id] == true, trainer = trainer }
    end
    local result = { main = {}, secondary = {} }
    if count < 2 then
        for _, wanted in ipairs({ true, false }) do
            for _, id in ipairs(mains) do
                if not known[id] and (advised[id] == true) == wanted then
                    result.main[#result.main + 1] = row(id)
                end
            end
        end
    end
    for _, id in ipairs(secondaries) do
        if not known[id] then
            result.secondary[#result.secondary + 1] = row(id)
        end
    end
    result.second = count == 1
    return result
end

local function newRow(parent, core)
    local row = Theme.plate(parent)
    row:SetHeight(rowHeight)
    row.tile = addon.Art.iconTile(row, 36)
    row.tile:SetPoint("TOPLEFT", 12, -12)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 60, -10)
    row.name:SetWordWrap(false)
    row.chip = Theme.chip(row, "gold", L.professionAdvised)
    row.chip:SetPoint("TOPRIGHT", -10, -8)
    row.gives = Theme.text(row, "meta", colors.secondary)
    row.gives:SetPoint("TOPLEFT", 60, -30)
    row.gives:SetPoint("RIGHT", -10, 0)
    row.gives:SetWordWrap(false)
    row.trainer = Theme.text(row, "meta", colors.mint)
    row.trainer:SetPoint("BOTTOMLEFT", 60, 12)
    row.trainer:SetWordWrap(false)
    row.map = Theme.actionButton(row, "secondary", L.professionTrainerMap, 72, function()
        local place = row.entry and row.entry.trainer
        if place then
            addon.WorldMap.open(core.platform, place.map, place.x, place.y, place.npc)
        end
    end, 22)
    row.map:SetPoint("BOTTOMRIGHT", -10, 7)
    row.trainer:SetPoint("RIGHT", row.map, "LEFT", -8, 0)
    return row
end

function Learning.new(parent, core)
    local self = setmetatable({ core = core, rows = {}, headings = {} }, Learning)
    self.frame = CreateFrame("Frame", nil, parent)
    self.frame:Hide()
    for _, kind in ipairs({ "main", "secondary" }) do
        self.headings[kind] = addon.PageParts.heading(self.frame, L.professionLearn[kind])
    end
    return self
end

--- Shows what is left to learn, false when there is nothing. `art` maps a
--- skill line to its icon.
function Learning:show(missing, art)
    self.missing = missing
    local used = 0
    for _, kind in ipairs({ "main", "secondary" }) do
        local entries = missing and missing[kind] or {}
        self.headings[kind]:SetShown(#entries > 0)
        for _, entry in ipairs(entries) do
            used = used + 1
            local row = self.rows[used] or newRow(self.frame, self.core)
            self.rows[used], row.entry = row, entry
            addon.Art.setIconTile(row.tile, art[entry.id])
            Theme.setText(row.name, L.professionNames[entry.id])
            Theme.setText(row.gives, L.professionGives[entry.id])
            row.chip:SetShown(entry.advised)
            row.name:SetPoint("RIGHT", entry.advised and -(row.chip:GetWidth() + 18) or -10, 0)
            local trainer = entry.trainer
            local city = trainer
                and (
                    addon.NameCatalog.zoneName(self.core.platform, trainer.map)
                    or L.rewardProfessionZones[trainer.map]
                )
            Theme.setText(
                row.trainer,
                trainer and (city and L.signalListRow:format(trainer.npc, city) or trainer.npc) or ""
            )
            row.map:SetShown(trainer ~= nil)
            row:Show()
        end
    end
    if missing and missing.second then
        Theme.setText(self.headings.main.label, L.professionLearn.second)
    else
        Theme.setText(self.headings.main.label, L.professionLearn.main)
    end
    for index = used + 1, #self.rows do
        self.rows[index].entry = nil
        self.rows[index]:Hide()
    end
    self.frame:SetShown(used > 0)
    return used > 0
end

--- Places the rows from `top` down and returns the height they end at.
function Learning:arrange(top, width)
    local columns = width >= 520 and 2 or 1
    local tile = (width - (columns - 1) * gap) / columns
    local y, used = 0, 0
    for _, kind in ipairs({ "main", "secondary" }) do
        local count = self.missing and #self.missing[kind] or 0
        if count > 0 then
            local heading = self.headings[kind]
            heading:ClearAllPoints()
            heading:SetPoint("TOPLEFT", 0, -y)
            heading:SetWidth(width)
            y = y + headingHeight
            for index = 1, count do
                local row, column = self.rows[used + index], (index - 1) % columns
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", column * (tile + gap), -y)
                row:SetWidth(tile)
                if column == columns - 1 or index == count then
                    y = y + rowHeight + gap
                end
            end
            used, y = used + count, y + gap
        end
    end
    y = math.max(1, y - 2 * gap)
    self.frame:ClearAllPoints()
    self.frame:SetPoint("TOPLEFT", 0, -top)
    self.frame:SetSize(width, y)
    return top + y
end
