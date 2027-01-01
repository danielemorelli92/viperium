local _, addon = ...
local L, Widgets = addon.L, addon.Widgets
local Catalogue, Model, Mouse = addon.DungeonCatalogue, addon.DungeonLootModel, addon.DungeonLootView
local Picker = addon.DungeonPickerView

-- Dungeon e Raid with the joystick: the picture of each one, large for the one
-- chosen. LT and RT go from those for the level of the player to all of them
-- and to the raids.
local View = {}
View.__index = View
addon.PadDungeons = View

-- The dungeons of a group: the advised first, then by level as they are listed.
local function inGroup(shelves, group, rank)
    local list, place = {}, {}
    for _, index in ipairs(group == "suited" and { 1 } or group == "raid" and { 3 } or { 1, 2, 3 }) do
        for _, entry in ipairs(shelves[index]) do
            list[#list + 1] = entry
            place[entry.key] = (group == "suited" and rank[entry.key] or 1000) + #list / 1000
        end
    end
    table.sort(list, function(one, other)
        return place[one.key] < place[other.key]
    end)
    return list
end

function View:entryOf(entry)
    local platform, key = self.core.platform, entry.key
    local row = self.advised[key]
    local place = entry.zone and addon.NameCatalog.zoneName(platform, entry.zone)
    local level = Picker.levels(entry)
    local about = { level or L.dungeonLootRaid }
    if entry.raid and level then
        about[2] = L.dungeonLootRaid
    end
    local held = table.concat(Mouse.describe(self, key), " · ")
    local activity = row and row.activity
    self.subjects[key] = self.subjects[key] or addon.Art.dungeonSubject(key)
    return {
        key = key,
        title = Widgets.display(Catalogue.name(platform, key)),
        text = table.concat(about, " · "),
        label = place and Widgets.display(place) or L.padDungeon.label,
        lines = { table.concat(about, " · "), held ~= "" and held or Picker.bosses(key) },
        subject = self.subjects[key],
        open = function()
            self.go.dungeon(key)
        end,
        primary = activity and self.core.groups:ready() and {
            L.activityOpenGroup,
            function()
                self.go.group(activity)
            end,
        } or nil,
    }
end

function View:draw()
    local level = self.upgrades:level()
    local shelves, rank, names = Model.shelves(level), {}, {}
    self.advised = {}
    local snapshot = self.core.activities and self.core.activities:snapshot()
    for index, row in ipairs(snapshot and snapshot.dungeons or {}) do
        local key = row.dungeonKey
        if key and not self.advised[key] then
            self.advised[key], rank[key] = row, index
        end
    end
    self.snapshot, self.level = snapshot, level
    local groups, at = { "suited", "all", "raid" }, 1
    if not shelves[1][1] then
        -- Too low for all of them, or past them.
        table.remove(groups, 1)
    end
    for index, group in ipairs(groups) do
        names[index] = { group, L.dungeonFilters[group], #inGroup(shelves, group, rank) }
        at = group == self.group and index or at
    end
    self.group = names[at][1]
    self.suited = shelves[1]
    local entries = {}
    for index, entry in ipairs(inGroup(shelves, self.group, rank)) do
        entries[index] = self:entryOf(entry)
    end
    self.shelves:set({ { entries = entries } })
    self.shelves.bar:set(names, at, math.min(700, self.shelves.width))
end

-- The pieces of the suited dungeons are compared a few at a time.
function View:measure()
    for _, entry in ipairs(self.suited or {}) do
        local row = self.advised[entry.key]
        local items = not (row and row.loot) and Catalogue.equipment(entry.key) or {}
        if items[1] and not self.upgrades:done(items) then
            return self.upgrades:measure(items)
        end
    end
    return false
end

function View:refresh()
    local snapshot = self.core.activities and self.core.activities:snapshot()
    local width = self.shelves.pane:GetWidth()
    local found = self:measure()
    if
        found
        or not self.advised
        or self.snapshot ~= snapshot
        or self.level ~= self.upgrades:level()
        or self.drawn ~= width
    then
        self.drawn = width
        self:draw()
    end
end

function View.new(core, frame, title, go)
    local self = setmetatable({ core = core, go = go, signed = true, subjects = {} }, View)
    self.upgrades = addon.DungeonUpgrades.of(core)
    self.shelves = addon.PadShelves.new(core, frame, title)
    self.pane = self.shelves.pane
    self.shelves:turning(function(group)
        self.group = group
        self.shelves:fresh()
        self:draw()
    end)
    return self
end
