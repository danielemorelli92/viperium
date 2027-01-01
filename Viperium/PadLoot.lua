local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Catalogue, Model = addon.DungeonCatalogue, addon.DungeonLootModel

-- What a source drops, for who plays with the joystick: two columns of pieces
-- with what each one is worth for the character, the best first. The words of
-- the game on a piece show when the choice stops on it, and A opens the
-- comparison of what can be worn. In units of PadSheet's content.
local Loot = {}
Loot.__index = Loot
addon.PadLoot = Loot

local height, gap, titleHeight, columns = 50, 8, 26, 2
local requestsPerRefresh = 20

function Loot.new(core, parent, open)
    return setmetatable({
        core = core,
        parent = parent,
        open = open,
        upgrades = addon.DungeonUpgrades.of(core),
        tiles = {},
        titles = {},
        requested = {},
    }, Loot)
end

local function wearable(item)
    return item.facts ~= nil and item.facts.invType ~= nil and addon.pageAvailable("upgrades")
end

function Loot:tile(index)
    local tile = self.tiles[index]
    if tile then
        return tile
    end
    tile = CreateFrame("Button", nil, self.parent)
    tile:SetHeight(height)
    Theme.roundBox(tile, colors.surface, colors.divider)
    tile:SetScript("OnClick", function()
        if wearable(tile.item) then
            self.open(tile.item.id)
        end
    end)
    tile.idle = function()
        return not wearable(tile.item)
    end
    Widgets.itemIcon(tile, 34, 9)
    tile.back = Theme.pictureEdge(tile, tile.itemIcon, colors.frame, 34)
    tile.name = Theme.textLine(tile, "body", colors.text)
    tile.name:SetPoint("TOPLEFT", 54, -9)
    tile.text = Theme.textLine(tile, "meta", colors.secondary)
    tile.text:SetPoint("TOPLEFT", 54, -28)
    tile.gain = Theme.textLine(tile, "panel", colors.successText)
    tile.gain:SetPoint("RIGHT", -12, 0)
    tile.gain:SetJustifyH("RIGHT")
    self.tiles[index] = tile
    return tile
end

-- The name as the client has it; asked for once when it does not know it yet.
function Loot:name(id)
    local platform = self.core.platform
    local name = addon.NameCatalog.itemName(platform, id)
    if not name then
        self.pending = true
        if not self.requested[id] and self.left > 0 then
            self.requested[id], self.left = true, self.left - 1
            local api = platform.api.C_Item
            platform:read(api and api.RequestLoadItemDataByID, id)
        end
    end
    return name
end

function Loot:write(tile, item, width)
    local name, value = self:name(item.id), item.value or self.upgrades.values[item.id]
    local color = name and Theme.qualityColor(Theme.itemQuality(item.id)) or colors.muted
    Widgets.setItem(tile, item.id)
    tile.back:SetColorTexture(unpack(color))
    Theme.setText(tile.gain, value and addon.ComparisonPresentation.brief(value) or "")
    local room = width - 54 - 12 - (value and math.ceil(Theme.textWidth(tile.gain, 8)) + 10 or 0)
    tile.name:SetTextColor(unpack(color))
    tile.name:SetWidth(room)
    tile.text:SetWidth(room)
    Theme.fitText(tile.name, Widgets.display(name or L.activityLootItemLoading), "body", room)
    Theme.fitText(
        tile.text,
        addon.DungeonLootView.detail(item, item.group.name ~= nil or item.group.id ~= nil),
        "meta",
        room
    )
end

-- The pieces of some sources, each once, in the order of the loot page.
function Loot:sections(groups)
    local platform, upgrades = self.core.platform, self.upgrades
    local member, seen, items = upgrades:member(), {}, {}
    for _, group in ipairs(groups) do
        for _, id in ipairs(group.items) do
            if not seen[id] then
                seen[id], items[#items + 1] = true, id
            end
        end
    end
    return Model.sections({ items = items }, {
        classID = member and member.classID,
        level = member and member.level,
        contexts = function()
            return upgrades:contexts()
        end,
        facts = function(id)
            return Catalogue.itemFacts(platform, id)
        end,
        gain = function(id)
            return upgrades.values[id] and upgrades.values[id].percent
        end,
    })
end

--- Draws the loot of some sources from `top` down; returns where it ends.
function Loot:draw(groups, width, top)
    return self:list(self:sections(groups), width, top)
end

--- Draws sections = { { kind or title, rows } }; returns also how many pieces.
function Loot:list(sections, width, top)
    self.left, self.pending = requestsPerRefresh, false
    local side = math.floor((width - (columns - 1) * gap) / columns)
    local y, used = top, 0
    for index, section in ipairs(sections) do
        local title = self.titles[index]
        if not title then
            title = Theme.textLine(self.parent, "panel", colors.goldTitle)
            self.titles[index] = title
        end
        title:SetPoint("TOPLEFT", 2, -y - 4)
        Theme.setText(title, section.title or L.dungeonLootGroups[section.kind])
        title:Show()
        y = y + titleHeight
        for place, item in ipairs(section.rows) do
            used = used + 1
            local tile, column = self:tile(used), (place - 1) % columns
            tile.item, tile.entry = item, item.id
            tile:SetWidth(side)
            tile:ClearAllPoints()
            tile:SetPoint("TOPLEFT", column * (side + gap), -y)
            self:write(tile, item, side)
            tile:Show()
            if column == columns - 1 or place == #section.rows then
                y = y + height + gap
            end
        end
        y = y + 4
    end
    self:hide(used, #sections)
    return y, used
end

--- Hides what stands after so many pieces and titles.
function Loot:hide(tiles, titles)
    for index = (tiles or 0) + 1, #self.tiles do
        self.tiles[index]:Hide()
    end
    for index = (titles or 0) + 1, #self.titles do
        self.titles[index]:Hide()
    end
end
