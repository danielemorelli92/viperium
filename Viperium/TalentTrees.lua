local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
-- The three talent trees of a class with the ranks a guide asks for and, next
-- to them, what the player has. The icons are the client's.
local Trees = {}
Trees.__index = Trees
addon.TalentTrees = Trees

local rows, columns, headHeight, gap = 7, 4, 26, 8

function Trees.new(parent)
    local pane = CreateFrame("Frame", nil, parent)
    return setmetatable({ pane = pane, trees = {}, nodes = {}, lines = {} }, Trees)
end

function Trees:tree(index)
    local tree = self.trees[index]
    if not tree then
        tree = Theme.plate(self.pane)
        tree.name = Theme.text(tree, "meta", colors.goldTitle)
        tree.name:SetPoint("TOPLEFT", 8, -7)
        tree.name:SetWordWrap(false)
        tree.count = Theme.text(tree, "meta", colors.text)
        tree.count:SetPoint("TOPRIGHT", -8, -7)
        tree.name:SetPoint("RIGHT", tree.count, "LEFT", -4, 0)
        self.trees[index] = tree
    end
    return tree
end

local function showTooltip(node)
    local lines = { L.classGuideTalentAdvice:format(node.target, node.maximum) }
    if node.own then
        lines[2] = L.classGuideTalentOwn:format(node.own)
    end
    Theme.showTooltip(node, node.title, lines)
end

function Trees:node(index)
    local node = self.nodes[index]
    if not node then
        node = CreateFrame("Frame", nil, self.pane)
        node:EnableMouse(true)
        node.edge = Theme.rectangle(node, colors.divider, "BORDER")
        node.edge:SetAllPoints()
        node.icon = node:CreateTexture(nil, "ARTWORK")
        node.icon:SetPoint("TOPLEFT", 2, -2)
        node.icon:SetPoint("BOTTOMRIGHT", -2, 2)
        node.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        node.back = Theme.rectangle(node, Theme.hex("#0A0F0D"), "OVERLAY")
        node.back:SetHeight(13)
        node.rank = Theme.text(node, "label", colors.text, "OVERLAY")
        node.rank:SetPoint("CENTER", node, "BOTTOM", 0, 1)
        node.back:SetPoint("CENTER", node.rank)
        node:SetScript("OnEnter", showTooltip)
        node:SetScript("OnLeave", Theme.hideTooltip)
        self.nodes[index] = node
    end
    return node
end

-- The requirement of a talent, as a line from the one above it.
function Trees:line(index, x, y, width, height, lit)
    local line = self.lines[index]
    if not line then
        line = Theme.rectangle(self.pane, colors.divider, "OVERLAY")
        self.lines[index] = line
    end
    line:SetColorTexture(unpack(lit and colors.gold or colors.divider))
    line:ClearAllPoints()
    line:SetPoint("TOPLEFT", x, -y)
    line:SetSize(width, height)
    line:Show()
end

local good, todo, wrong = colors.success, colors.goldBright, colors.danger

-- The caption and its color: with the player's talents, theirs over what the
-- guide asks for.
local function rankText(target, own, maximum)
    if not own then
        return target > 0 and ("%d/%d"):format(target, maximum) or "", colors.goldBright
    elseif target == 0 then
        return own > 0 and tostring(own) or "", wrong
    end
    return ("%d/%d"):format(own, target), own < target and todo or own > target and wrong or good
end

--- Draws the trees on a width; `target` are the guide's ranks by spell ID,
--- `own` the player's or nil. Returns the height.
function Trees:set(platform, classID, target, own, width)
    local talents = addon.ClassTalents[classID]
    local treeWidth = math.floor((width - 2 * gap) / 3)
    local cell = math.min(46, math.floor((treeWidth - 8) / columns))
    local size = math.min(32, cell - 6)
    local height = headHeight + rows * (size + 14) + 8
    local count, lines = 0, 0
    for index, tree in ipairs(talents) do
        local frame, points = self:tree(index), 0
        local left = (index - 1) * (treeWidth + gap)
        frame:SetSize(treeWidth, height)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", left, 0)
        local margin, places = left + (treeWidth - cell * columns + cell - size) / 2, {}
        for _, talent in ipairs(tree) do
            count = count + 1
            local node = self:node(count)
            node:SetFrameLevel((frame:GetFrameLevel() or 1) + 2)
            local x = margin + (talent[4] - 1) * cell
            local y = headHeight + (talent[3] - 1) * (size + 14)
            places[talent[1]] = { x = x, y = y }
            local wanted, has = target[talent[1]] or 0, own and (own[talent[1]] or 0)
            points = points + wanted
            node:ClearAllPoints()
            node:SetPoint("TOPLEFT", x, -y)
            node:SetSize(size, size)
            node.target, node.maximum, node.own = wanted, talent[5], has
            local name, texture = addon.ClassGuide.spell(platform, talent[1])
            node.title = name
            node.icon:SetTexture(texture)
            local used = wanted > 0 or (has or 0) > 0
            if node.icon.SetDesaturated then
                node.icon:SetDesaturated(not used)
            end
            node.icon:SetAlpha(used and 1 or 0.35)
            local text, color = rankText(wanted, has, talent[5])
            node.edge:SetColorTexture(unpack(used and (own and color or colors.gold) or colors.divider))
            Theme.setText(node.rank, text)
            node.rank:SetTextColor(unpack(color))
            node.back:SetWidth(math.ceil(Theme.textWidth(node.rank, 6)) + 6)
            node.back:SetShown(text ~= "")
            node:Show()
        end
        for _, talent in ipairs(tree) do
            local from, to = places[talent[6]], places[talent[1]]
            local lit = (target[talent[1]] or 0) > 0
            if from and from.x == to.x then
                lines = lines + 1
                self:line(lines, to.x + size / 2 - 1, from.y + size + 8, 2, to.y - from.y - size - 8, lit)
            elseif from and from.y == to.y then
                lines = lines + 1
                local x = math.min(from.x, to.x) + size
                self:line(lines, x, to.y + size / 2 - 1, math.abs(from.x - to.x) - size, 2, lit)
            end
        end
        Theme.setText(frame.name, L.classGuideTrees[classID][index])
        Theme.setText(frame.count, tostring(points))
    end
    for index = count + 1, #self.nodes do
        self.nodes[index]:Hide()
    end
    for index = lines + 1, #self.lines do
        self.lines[index]:Hide()
    end
    self.pane:SetSize(width, height)
    return height
end
