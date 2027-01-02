local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
-- The numbered steps of a guide: those behind are green and marked done, the
-- next one stands out with what to do now, the others wait. The dungeon keys,
-- the guide of a piece of equipment and a dungeon quest draw it.
local List = {}
List.__index = List
addon.StepList = List

local markerSize, textLeft, gap = 28, 42, 9
local buttonHeight = 30

function List.new(parent)
    return setmetatable({ parent = parent, rows = {} }, List)
end

local function newRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    row.fill = Theme.rectangle(row, colors.surface)
    row.fill:SetAllPoints()
    Theme.shape(row.fill, "right")
    row.bar = Theme.rectangle(row, colors.gold, "ARTWORK")
    row.bar:SetPoint("TOPLEFT")
    row.bar:SetPoint("BOTTOMLEFT")
    row.bar:SetWidth(3)
    row.line = Theme.line(row, "BOTTOM", colors.divider)
    row.ring = Theme.disc(row, markerSize, colors.gold, "ARTWORK", 0)
    row.disc = Theme.disc(row, markerSize - 3, colors.content, "ARTWORK", 1)
    row.disc:SetPoint("CENTER", row.ring)
    row.number = Theme.text(row, "body", colors.goldTitle)
    row.number:SetPoint("CENTER", row.ring)
    row.state = Theme.text(row, "meta", colors.successText)
    row.state:SetJustifyH("RIGHT")
    row.state:SetWordWrap(false)
    row.people = Theme.textLine(row, "meta", colors.successText, true)
    row.title = Theme.text(row, "body", colors.text)
    row.title:SetWordWrap(true)
    row.meta = Theme.text(row, "meta", colors.secondary)
    row.meta:SetWordWrap(true)
    row.buttons = {}
    return row
end

-- The small button on the right of a row; the width it takes.
local function placeSide(row, side, right)
    if side and not row.side then
        row.side = Theme.actionButton(row, "secondary", "", 70, function(own)
            if own.action then
                own.action()
            end
        end, 24)
    end
    if row.side then
        row.side:SetShown(side ~= nil)
    end
    if not side then
        return 0
    end
    Theme.setText(row.side.label, side[1])
    row.side.action = side[2]
    row.side:SetWidth(math.max(70, math.ceil(Theme.textWidth(row.side.label, 7)) + 24))
    row.side:ClearAllPoints()
    row.side:SetPoint("TOPRIGHT", -right, -gap)
    return row.side:GetWidth() + 12
end

local function rowButton(row, index)
    local button = row.buttons[index]
    if not button then
        button = Theme.actionButton(row, index == 1 and "primary" or "secondary", "", 100, function(own)
            if own.action then
                own.action()
            end
        end, buttonHeight)
        row.buttons[index] = button
    end
    return button
end

--- Draws the steps from `top` in a column `width` wide; the height reached.
--- step = { title, meta, state = "done" | "current" | "todo", note, waiting = the
--- note is of something that comes later, buttons =
--- { { caption, action, disabled = } }, side = { caption, action } for a small
--- button on the right, people = who else is at this step, under the note }. The
--- next step is `chosen`, or the first one not
--- done.
function List:draw(steps, width, left, top, chosen)
    local y, next = top, chosen
    for index, step in ipairs(steps) do
        next = next or step.state ~= "done" and index or nil
    end
    for index = 1, math.max(#self.rows, #steps) do
        local step = steps[index]
        local row = self.rows[index] or newRow(self.parent)
        self.rows[index] = row
        row:SetShown(step ~= nil)
        if step then
            local done = step.state == "done"
            local ahead = index == next
            local inset = ahead and 14 or 0
            row.fill:SetShown(ahead)
            row.bar:SetShown(ahead)
            row.line:SetShown(not ahead)
            row.ring:SetVertexColor(unpack(done and colors.success or colors.gold))
            row.disc:SetVertexColor(unpack(done and colors.selected or colors.content))
            row.number:SetTextColor(unpack(done and colors.successText or colors.goldTitle))
            Theme.setText(row.number, tostring(index))
            local note = step.note or done and L.stepDone or ahead and L.stepNext or ""
            Theme.setText(row.state, note)
            row.state:SetTextColor(
                unpack(done and colors.successText or step.waiting and colors.muted or colors.goldTitle)
            )
            row.state:ClearAllPoints()
            local edge = ahead and 14 or 2
            local taken = placeSide(row, step.side, edge)
            row.state:SetPoint("TOPRIGHT", -(edge + taken), -gap - 2)
            taken = taken + (note ~= "" and math.ceil(Theme.textWidth(row.state, 6)) + 12 or 0)
            local room = math.max(60, width - inset * 2 - textLeft - taken)
            row.title:ClearAllPoints()
            row.title:SetPoint("TOPLEFT", inset + textLeft, -gap)
            row.title:SetWidth(room)
            row.title:SetTextColor(unpack(done and colors.muted or colors.text))
            Theme.setText(row.title, step.title or "")
            local height = gap + math.ceil(row.title:GetStringHeight() or 16)
            row.people:SetShown(step.people ~= nil)
            Theme.setText(row.people, step.people or "")
            local beside = 0
            if step.people then
                row.people:ClearAllPoints()
                row.people:SetPoint("TOPRIGHT", -edge, -height - 3)
                beside = math.ceil(Theme.textWidth(row.people, 6)) + 12
            end
            row.meta:SetShown(step.meta ~= nil)
            Theme.setText(row.meta, step.meta or "")
            if step.meta then
                row.meta:ClearAllPoints()
                row.meta:SetPoint("TOPLEFT", inset + textLeft, -height - 3)
                row.meta:SetWidth(step.side and room or math.max(60, width - inset * 2 - textLeft - beside))
                height = height + 3 + math.ceil(row.meta:GetStringHeight() or 14)
            end
            local buttons, x = step.buttons or {}, inset + textLeft
            for at = 1, math.max(#row.buttons, #buttons) do
                local entry = buttons[at]
                local button = entry and rowButton(row, at) or row.buttons[at]
                button:SetShown(entry ~= nil)
                if entry then
                    Theme.setText(button.label, entry[1])
                    button.action = entry[2]
                    if at == 1 then
                        Theme.styleButton(button, entry.quiet and "secondary" or "primary")
                    end
                    button:SetEnabled(not entry.disabled)
                    local wide = math.ceil(Theme.textWidth(button.label, 7)) + 30
                    button:SetWidth(wide)
                    button:ClearAllPoints()
                    button:SetPoint("TOPLEFT", x, -height - 10)
                    x = x + wide + 10
                end
            end
            height = height + (#buttons > 0 and buttonHeight + 10 or 0)
            height = math.max(markerSize + 2 * gap, height + gap + 1)
            row.ring:ClearAllPoints()
            if #buttons > 0 then
                row.ring:SetPoint("TOPLEFT", inset, -gap)
            else
                row.ring:SetPoint("LEFT", inset, 0)
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", left, -y)
            row:SetSize(width, height)
            y = y + height + (ahead and 6 or 0)
        end
    end
    self.next = next
    return y
end

--- The button that puts a guide in Panoramica or takes it away, with a ring that
--- becomes a check; set(id) says which one.
local Follow = {}
addon.FollowButton = Follow

--- `bare` has the words and the sign alone, for the row of the chapters.
function Follow.new(parent, core, height, bare)
    local button
    button = Theme.actionButton(parent, bare and "plain" or "secondary", L.guideFollow, 134, function()
        local guides = addon.Guides.of(core)
        if button.id and guides:follow(button.id, not guides:follows(button.id)) then
            Follow.set(button, button.id)
        end
    end, height or 34)
    button.sign = Theme.icon(button, "ring", 14, colors.muted)
    button.sign:SetPoint("LEFT", bare and 2 or 12, 0)
    button.label:ClearAllPoints()
    button.label:SetPoint("LEFT", button.sign, "RIGHT", 6, 0)
    button:SetWidth(math.ceil(Theme.textWidth(button.label, 7)) + (bare and 24 or 46))
    Theme.hint(button, function()
        local followed = button.id and addon.Guides.of(core):follows(button.id)
        return button.id and L.guideFollow, { followed and L.guideFollowedHint or L.guideFollowHint }
    end)
    button.core = core
    -- A guide taken away elsewhere may have made room for this one.
    button:HookScript("OnShow", function()
        Follow.set(button, button.id)
    end)
    return button
end

function Follow.set(button, id)
    button.id = id
    button:SetShown(id ~= nil)
    if id then
        local guides = addon.Guides.of(button.core)
        local followed = guides:follows(id)
        local full = not followed and guides:full()
        Theme.allow(button, not full, full and L.guideFullHint:format(addon.Guides.limit))
        Theme.setIcon(
            button.sign,
            followed and "check" or "ring",
            followed and colors.successText or colors.muted
        )
        if not full then
            button.label:SetTextColor(unpack(followed and colors.successText or colors.text))
        end
    end
end
