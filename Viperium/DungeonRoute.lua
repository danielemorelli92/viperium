local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Catalogue, Guide, Portrait = addon.DungeonCatalogue, addon.DungeonGuide, addon.BossPortrait
-- The bosses of a dungeon as rows of tokens, in the order they are met: the level
-- at the bottom, how many pieces are for the player at the top. A click opens the
-- guide. The stops of the guide have the route and the enemies too.
local Route = {}
Route.__index = Route
addon.DungeonRoute = Route

local tokenSize, cellMaximum, cellHeight = 66, 132, 122
-- A dungeon whose stops fit in one row may use narrower cells.
local cellMinimum, cellTight = 100, 82

--- The stops of a dungeon: { kind, name, group, guide, position } and how
--- many of them are bosses.
function Route.stops(key)
    local guide, journal = Guide.get(key), Catalogue.lootGroups(key)
    local stops = { { kind = "overview", glyph = "arrow", name = L.dungeonGuideOverview } }
    if #guide.mobs > 0 then
        stops[2] = { kind = "mobs", glyph = "kill", name = L.dungeonGuideMobs }
    end
    local bosses = 0
    for _, source in ipairs(journal and journal.groups or {}) do
        if source.index then
            bosses = bosses + 1
            stops[#stops + 1] = {
                kind = "boss",
                group = source,
                name = Widgets.display(Catalogue.sourceName(source)),
                guide = guide.bosses[source.id],
                position = source.index,
            }
        end
    end
    return stops, bosses
end

--- What a stop is about, in a few words: the plan of a boss.
function Route.about(stop)
    if stop.kind == "overview" then
        return L.dungeonGuideOverviewInfo
    elseif stop.kind == "mobs" then
        return L.dungeonGuideMobsInfo
    end
    return stop.guide and L.dungeonGuidePlans[stop.guide.plan][1] or L.dungeonGuideMissing
end

-- A round token with a glyph, for the stops that are not a boss.
function Route.glyph(parent, size)
    local token = CreateFrame("Frame", nil, parent)
    token:SetSize(size, size)
    token.ring = Theme.disc(token, size, colors.frame, "BORDER", 0)
    token.ring:SetPoint("CENTER")
    Theme.disc(token, size - 5, Theme.hex("#0E1713"), "BORDER", 1):SetPoint("CENTER")
    token.glyph = token:CreateTexture(nil, "ARTWORK")
    token.glyph:SetSize(math.floor(size * 0.52), math.floor(size * 0.52))
    token.glyph:SetPoint("CENTER")
    return token
end

--- Shows a stop on a pair of tokens: portrait for a boss, glyph otherwise.
function Route.setToken(face, badge, platform, stop)
    face:SetShown(stop.kind == "boss")
    badge:SetShown(stop.kind ~= "boss")
    if stop.kind == "boss" then
        Portrait.set(face, platform, stop.group)
    else
        addon.DungeonGuideDiagram.glyph(badge.glyph, stop.glyph, colors.goldTitle)
    end
end

--- The green circle with the number of pieces that are better for the player.
function Route.count(parent)
    local badge = CreateFrame("Frame", nil, parent)
    badge:SetSize(22, 22)
    Theme.disc(badge, 22, colors.successText, "BORDER", 0):SetPoint("CENTER")
    Theme.disc(badge, 20, colors.selected, "BORDER", 1):SetPoint("CENTER")
    badge.text = Theme.text(badge, "chip", colors.text)
    badge.text:SetPoint("CENTER")
    return badge
end

function Route.new(parent, platform, choose)
    local frame = CreateFrame("Frame", nil, parent)
    return setmetatable(
        { frame = frame, platform = platform, choose = choose, cells = {}, lines = {}, stops = {} },
        Route
    )
end

function Route:cell(index)
    local cell = self.cells[index]
    if cell then
        return cell
    end
    cell = CreateFrame("Button", nil, self.frame)
    cell:SetHeight(cellHeight)
    Theme.roundHover(cell)
    cell.face = Portrait.new(cell, tokenSize)
    cell.face:SetPoint("TOP", 0, -4)
    cell.sign = Route.glyph(cell, tokenSize)
    cell.sign:SetPoint("TOP", 0, -4)
    local over = CreateFrame("Frame", nil, cell)
    over:SetAllPoints()
    over:SetFrameLevel((cell:GetFrameLevel() or 1) + 5)
    cell.better = Route.count(over)
    cell.better:SetPoint("CENTER", cell.face, "TOPRIGHT", -10, -10)
    cell.name = Theme.text(cell, "body", colors.text)
    cell.name:SetPoint("TOP", 0, -tokenSize - 14)
    cell.name:SetJustifyH("CENTER")
    cell.name:SetWordWrap(true)
    if cell.name.SetMaxLines then
        cell.name:SetMaxLines(2)
    end
    cell.about = Theme.text(cell, "label", colors.muted)
    cell.about:SetPoint("TOP", cell.name, "BOTTOM", 0, -2)
    cell.about:SetJustifyH("CENTER")
    cell.about:SetWordWrap(true)
    if cell.about.SetMaxLines then
        cell.about:SetMaxLines(2)
    end
    cell:SetScript("OnClick", function(control)
        self.choose(control.stop)
    end)
    Theme.hint(cell, function(control)
        return control.stop.name, { Route.about(control.stop), control.items }
    end)
    self.cells[index] = cell
    return cell
end

--- The bosses of a dungeon; with `all` also the way through and the enemies, first.
function Route:set(key, all)
    self.stops = {}
    for _, stop in ipairs((Route.stops(key))) do
        if all or stop.kind == "boss" then
            self.stops[#self.stops + 1] = stop
        end
    end
end

--- The token of a stop, which may come from another reading of the dungeon.
function Route:token(wanted)
    for index, stop in ipairs(self.stops) do
        if stop.kind == wanted.kind and stop.group == wanted.group then
            return self.cells[index]
        end
    end
end

--- count(items): the known upgrades among the loot of a boss.
function Route:arrange(width, count)
    local stops = self.stops
    local single = #stops * cellTight <= width
    local columns = single and math.max(1, #stops) or math.max(1, math.floor(width / cellMinimum))
    local cellWidth = math.min(cellMaximum, math.floor(width / columns))
    local rows = math.ceil(#stops / columns)
    for index, stop in ipairs(stops) do
        local cell = self:cell(index)
        local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
        cell.stop = stop
        cell:SetWidth(cellWidth)
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", column * cellWidth, -row * cellHeight)
        cell.name:SetWidth(cellWidth - 4)
        cell.about:SetWidth(cellWidth - 4)
        Route.setToken(cell.face, cell.sign, self.platform, stop)
        Theme.fitText(cell.name, stop.name, cellWidth < 96 and "meta" or "body", cellWidth - 4)
        Theme.setText(cell.about, stop.group and stop.group.rare and L.dungeonLootRare or "")
        cell.about:SetTextColor(unpack(colors.sky))
        local better = stop.group and count(stop.group.items) or 0
        cell.better:SetShown(better > 0)
        Theme.setText(cell.better.text, tostring(better))
        cell.items = better == 1 and L.dungeonLootOneBetter
            or better > 1 and L.dungeonLootBetter:format(better)
            or nil
        cell:Show()
    end
    for index = #stops + 1, #self.cells do
        self.cells[index]:Hide()
    end
    -- The line that joins the tokens of a row.
    for row = 1, math.max(rows, #self.lines) do
        local line = self.lines[row]
        if not line then
            line = Theme.rectangle(self.frame, colors.frame, "BACKGROUND")
            line:SetHeight(1)
            self.lines[row] = line
        end
        local inRow = math.min(columns, #stops - (row - 1) * columns)
        line:SetShown(row <= rows and inRow > 1)
        if inRow > 1 then
            line:ClearAllPoints()
            line:SetPoint("TOPLEFT", cellWidth / 2, -(row - 1) * cellHeight - 4 - tokenSize / 2)
            line:SetWidth((inRow - 1) * cellWidth)
        end
    end
    local height = rows * cellHeight
    self.frame:SetSize(width, height)
    return height
end
