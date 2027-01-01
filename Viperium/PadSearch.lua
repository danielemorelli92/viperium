local _, addon = ...
local L, Theme, display = addon.L, addon.Theme, addon.Widgets.display
local Search, Parts, Index = addon.SearchView, addon.PadParts, addon.SearchIndex

-- Cerca with the joystick: it opens on the letters (Letters.lua), and what they
-- found stays in a list, one kind at a time. X writes again. The search itself is
-- that of SearchView.
local View = setmetatable({}, { __index = Search })
View.__index = View
addon.PadSearch = View

-- The rows of a kind: more letters find what is beyond them.
local mostRows = 60
local drawEvery = 0.2

-- The same result keeps its key when the names that arrive draw the list again.
local function keyOf(kind, entry)
    local target = entry.member and entry.member.guid or entry.id or entry.page or entry.key or entry.dungeon
    return table.concat({ kind, tostring(target), tostring(entry.name) }, ":")
end

function View:entryOf(entry)
    local member, item = entry.member, Search.itemOf(entry)
    local name, detail = display(entry.name), self:detail(entry)
    local dungeon = entry.dungeon or entry.kind == "dungeon" and entry.key
    return {
        name = name,
        text = detail,
        color = member and Theme.classColor(member.classID) or nil,
        classID = member and member.classID,
        online = member and member.presence == "memberStatusOnline",
        item = not member and item or nil,
        icon = not member and not item and Search.signOf(entry) or nil,
        open = function()
            self:choose(entry)
        end,
        primary = self.again,
        sheet = function()
            return {
                title = name,
                color = member and Theme.classColor(member.classID) or item and Theme.qualityColor(
                    Theme.itemQuality(item)
                ) or nil,
                text = detail,
                subject = dungeon and addon.Art.dungeonSubject(dungeon) or nil,
                note = self.result and L.padSearch.words:format(display(addon.trim(self.field:GetText())))
                    or nil,
            }
        end,
    }
end

function View:draw()
    if not self.pages then
        self:readPages()
    end
    local result = self.index:find(self.field:GetText(), self.pages)
    self.result = result
    self.fresh, self.nextDraw = nil, (self.core.platform:time() or 0) + drawEvery
    local shown = result or { shortcuts = self.index:shortcuts(self.pages), order = { "shortcuts" } }
    local names, known = {}, false
    for _, kind in ipairs(shown.order) do
        if #shown[kind] > 0 then
            names[#names + 1] = { kind, L.searchKinds[kind], result and #shown[kind] or nil }
            known = known or kind == self.listed
        end
    end
    -- Other words may find nothing of the kind shown.
    self.listed = known and self.listed or names[1] and names[1][1] or nil
    local entries = {}
    for index, entry in ipairs(self.listed and shown[self.listed] or {}) do
        if index <= mostRows then
            entries[index] = {
                key = keyOf(self.listed, entry),
                make = function()
                    return self:entryOf(entry)
                end,
            }
        end
    end
    if not entries[1] then
        entries[1] = {
            key = "again",
            extra = true,
            name = L.padSearch.again,
            text = result and L.padSearch.words:format(display(addon.trim(self.field:GetText()))) or nil,
            icon = "search",
            verb = L.padSearch.write,
            open = self.again[2],
            sheet = function()
                return {
                    title = L.padSearch.again,
                    note = result and (self.index:pending() and L.searchWait or L.searchNothing)
                        or L.searchHint,
                }
            end,
        }
    end
    self.drawn = true
    self.list:set(names[1] and names or { { "none", L.search } }, self.listed or "none", entries)
    addon.Letters.refresh(self.field)
end

--- Opened from the wheel or the bar: on the letters, unless the words are there.
function View:begin(typed)
    self:readPages()
    self.listed = nil
    self.asking = not typed
    self.field:SetText(typed or "")
    self:draw()
end

function View.new(core, frame, heading, go)
    local pane = Parts.pane(frame, heading)
    local self = setmetatable({ core = core, pane = pane, go = go, signed = true }, View)
    self.index = Index.new(core)
    self.again = {
        L.padSearch.write,
        function()
            addon.GamepadPage.write(self.field)
        end,
    }
    self.list = addon.PadList.new(core, pane, function(key)
        self.listed = key
        self:draw()
    end)
    local field = Theme.textField(pane, 300, L.searchHint, 80)
    field:Hide()
    field.letterTitle = L.search
    field.letters = function(text)
        return self:letters(text)
    end
    field:HookScript("OnTextChanged", function()
        self.listed = nil
        self:draw()
    end)
    self.field, self.asking = field, true
    -- Shown again without words it asks for them; back from a result it has them.
    pane:SetScript("OnShow", function()
        self.asking = self.asking or field:GetText() == ""
    end)
    pane:SetScript("OnUpdate", function()
        self:step()
    end)
    return self
end
