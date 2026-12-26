local _, addon = ...
-- A block of facts: names in a column on the left, values beside them. Pages
-- use it where several unrelated facts would otherwise run into one text.
--
-- The list of a block holds, in order:
--   { title = "...", hint = "..." }  starts a group; the hint is optional
--   { "Name", "value", detail = "...", tone = "success" }  one fact
--   "Sentence."  a remark over the whole width
local Theme = addon.Theme
local colors = Theme.colors

local Facts = {}

local GAP, ROW_GAP, GROUP_GAP, COLUMN_GAP = 10, 5, 12, 28
-- From this width on, the groups sit side by side.
local TWO_COLUMNS = 600
local tones = { success = "successText", muted = "muted" }

local function wrapping(parent, style, color)
    local text = Theme.text(parent, style, color)
    text:SetWordWrap(true)
    text:SetJustifyV("TOP")
    return text
end

local function textRow(block, index)
    local row = block.rows[index]
    if not row then
        row = {
            name = wrapping(block, "meta", colors.muted),
            value = wrapping(block, "meta", colors.text),
            detail = wrapping(block, "meta", colors.muted),
        }
        block.rows[index] = row
    end
    return row
end

local function titleRow(block, index)
    local row = block.titles[index]
    if not row then
        row = {
            rule = Theme.rectangle(block, colors.divider, "ARTWORK"),
            title = wrapping(block, "label", colors.gold),
            hint = wrapping(block, "meta", colors.muted),
        }
        Theme.pixelSize(row.rule, "SetHeight", 1)
        block.titles[index] = row
    end
    return row
end

local function fill(region, text)
    Theme.setText(region, text or "")
    region:SetShown(text ~= nil)
end

local function setFacts(block, list)
    block.list = list
    local titles, rows = 0, 0
    for _, entry in ipairs(list) do
        if type(entry) == "table" and entry.title then
            titles = titles + 1
            local row = titleRow(block, titles)
            fill(row.title, entry.title:upper())
            fill(row.hint, entry.hint)
        else
            rows = rows + 1
            local row, pair = textRow(block, rows), type(entry) == "table"
            fill(row.name, pair and entry[1] or nil)
            fill(row.value, pair and entry[2] or entry)
            fill(row.detail, pair and entry.detail or nil)
            row.value:SetTextColor(unpack(pair and colors[tones[entry.tone] or "text"] or colors.secondary))
        end
    end
    for index = titles + 1, #block.titles do
        local row = block.titles[index]
        row.rule:Hide()
        row.title:Hide()
        row.hint:Hide()
    end
    for index = rows + 1, #block.rows do
        local row = block.rows[index]
        row.name:Hide()
        row.value:Hide()
        row.detail:Hide()
    end
    block:SetShown(#list > 0)
end

-- The groups with their regions, measured for a column.
local function measured(block, width)
    local names = 0
    for index, row in ipairs(block.rows) do
        if row.name:IsShown() then
            names = math.max(names, math.ceil(Theme.textWidth(block.rows[index].name)) + GAP)
        end
    end
    names = math.min(names, math.floor(width * 0.42))
    local groups, titles, rows = {}, 0, 0
    local group
    local function add(region, x, room, gap)
        region:SetWidth(room)
        local height = math.ceil(region:GetStringHeight() or 0)
        group.items[#group.items + 1] = { region = region, x = x, y = group.height }
        group.height = group.height + height + gap
        return height
    end
    for _, entry in ipairs(block.list) do
        local title = type(entry) == "table" and entry.title
        if title or not group then
            group = { items = {}, height = 0 }
            groups[#groups + 1] = group
        end
        if title then
            titles = titles + 1
            local row = block.titles[titles]
            group.rule = row.rule
            add(row.title, 0, width, ROW_GAP)
            if entry.hint then
                add(row.hint, 0, width, ROW_GAP + 1)
            end
        else
            rows = rows + 1
            local row, pair = block.rows[rows], type(entry) == "table"
            local top = group.height
            add(row.value, pair and names or 0, pair and width - names or width, ROW_GAP)
            if pair then
                if entry.detail then
                    group.height = group.height - ROW_GAP + 1
                    add(row.detail, names, width - names, ROW_GAP)
                end
                -- A long name may need more lines than its value.
                local bottom = group.height
                group.height = top
                add(row.name, 0, names - GAP, ROW_GAP)
                group.height = math.max(bottom, group.height)
            end
        end
    end
    return groups
end

--- Places the facts in `width` and returns the height they take.
local function arrange(block, width)
    if not block.list or #block.list == 0 then
        return 0
    end
    local grouped = 0
    for index, entry in ipairs(block.list) do
        if index == 1 or type(entry) == "table" and entry.title then
            grouped = grouped + 1
        end
    end
    local two = grouped > 1 and width >= TWO_COLUMNS
    local column = two and math.floor((width - COLUMN_GAP) / 2) or width
    local heights = { 0, 0 }
    for _, group in ipairs(measured(block, column)) do
        local side = two and heights[2] < heights[1] and 2 or 1
        local x, y = (side - 1) * (column + COLUMN_GAP), heights[side]
        if group.rule then
            group.rule:SetShown(y > 0)
            if y > 0 then
                group.rule:ClearAllPoints()
                group.rule:SetPoint("TOPLEFT", x, -y)
                group.rule:SetWidth(column)
                y = y + GROUP_GAP - ROW_GAP
            end
        end
        for _, item in ipairs(group.items) do
            item.region:ClearAllPoints()
            item.region:SetPoint("TOPLEFT", x + item.x, -(y + item.y))
        end
        heights[side] = y + group.height + ROW_GAP
    end
    local height = math.max(1, math.max(heights[1], heights[2]) - 2 * ROW_GAP)
    block:SetSize(width, height)
    return height
end

--- A hidden, empty block: `setFacts(list)` fills it, `arrange(width)` places it.
function Facts.new(parent)
    local block = CreateFrame("Frame", nil, parent)
    block.rows, block.titles, block.list = {}, {}, {}
    block.setFacts, block.arrange = setFacts, arrange
    block:Hide()
    return block
end

addon.Facts = Facts
