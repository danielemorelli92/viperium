local source = assert(arg[1])
local addon = {}
for _, file in ipairs({ "Base", "Locale", "Profile", "SignalModel", "ProfessionAdvice", "RewardRecipeMaterials" }) do
    assert(loadfile(source .. "/" .. file .. ".lua"))("Viperium", addon)
end
local firstAid = { id = 129, name = "Primo soccorso", rank = 150, maximum = 150 }
local skinning = { id = 393, name = "Scuoiatura", rank = 75, maximum = 75 }
local profile = { professions = { values = { firstAid, skinning } }, recipes = {} }
-- Inert frames that remember their anchors and heights, for the layout check.
unpack = table.unpack or unpack
local function frame()
    local methods = {
        Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false end,
        SetShown = function(self, shown) self.shown = shown end,
        IsShown = function(self) return self.shown end,
        IsVisible = function(self) return self.shown end,
        SetEnabled = function(self, enabled) self.enabled = enabled end,
        SetText = function(self, value) self.text = value end,
        GetText = function(self) return rawget(self, "text") end,
        ClearAllPoints = function(self) self.points = {} end,
        SetPoint = function(self, point, relative, _, x, y)
            if type(relative) == "number" then x, y, relative = relative, _, nil end
            self.points = rawget(self, "points") or {}
            self.points[point] = { relative = relative, x = x, y = y }
        end,
        SetHeight = function(self, height) self.height = height end,
        SetWidth = function(self, width) self.width = width end,
        SetSize = function(self, width, height) self.width, self.height = width, height end,
        GetWidth = function() return 500 end,
        GetHeight = function() return 500 end,
        GetStringHeight = function() return 20 end,
        GetVerticalScroll = function() return 0 end,
    }
    methods.CreateTexture = frame
    return setmetatable({ shown = true }, { __index = function(_, key) return methods[key] or function() end end })
end

CreateFrame = frame
local function surface(_, click)
    local widget = frame()
    widget.click, widget.fill = click, frame()
    return widget
end
addon.Theme = {
    surface = surface, plate = frame, rectangle = frame, label = frame,
    colors = { selected = {}, surface = {} },
    button = function(_, text, _, _, click)
        local widget = surface(nil, click)
        widget.text = text
        return widget
    end,
    setText = function(widget, value) widget:SetText(value) end,
}
local function inert()
    local widget = surface()
    for _, key in ipairs({ "title", "count", "body", "header", "label", "value", "meta", "caption", "edge", "lip" }) do
        widget[key] = frame()
    end
    widget.buttons, widget.select, widget.rename = {}, function() end, function() end
    return widget
end
addon.Theme.hex = function() return {} end
addon.Theme.font = function(region) return region end
addon.Theme.styleButton = function(control) return control end
addon.Theme.buttonStyles = setmetatable({}, { __index = function() return {} end })
addon.Theme.chipStyles = setmetatable({}, { __index = function() return { {}, {}, {} } end })
setmetatable(addon.Theme, { __index = function() return inert end })
setmetatable(addon.Theme.colors, { __index = function() return {} end })
addon.Widgets = {
    display = function(value) return value end,
    itemIcon = function(parent) parent.itemIcon = frame() end,
    setItem = function() end,
}
local zones = { [1445] = "Dustwallow Marsh", [1454] = "Orgrimmar" }
addon.NameCatalog = {
    zoneName = function(_, id) return zones[id] end,
    itemName = function() end,
    questName = function() end,
}
assert(loadfile(source .. "/GameNames.lua"))("Viperium", addon)
assert(loadfile(source .. "/WorldMap.lua"))("Viperium", addon)
assert(loadfile(source .. "/ProfessionPairs.lua"))("Viperium", addon)
assert(loadfile(source .. "/ProfessionChoice.lua"))("Viperium", addon)
assert(loadfile(source .. "/Art.lua"))("Viperium", addon)
assert(loadfile(source .. "/PageParts.lua"))("Viperium", addon)
assert(loadfile(source .. "/RewardRecipeMaterialsView.lua"))("Viperium", addon)

-- Map APIs: every call is recorded.
local calls, combat, canSet, userWaypoint
local function reset()
    calls, combat, canSet, userWaypoint = {}, false, true, nil
end
reset()
local api = {
    UnitFactionGroup = function() return "Horde" end,
    GetItemCount = function() end,
    InCombatLockdown = function() return combat end,
    OpenWorldMap = function(map) calls[#calls + 1] = "open:" .. map end,
    UiMapPoint = {
        CreateFromCoordinates = function(map, x, y)
            calls[#calls + 1] = ("point:%d:%.3f:%.3f"):format(map, x, y)
            return { uiMapID = map, position = { x = x, y = y } }
        end,
    },
    C_Map = {
        CanSetUserWaypointOnMap = function() return canSet end,
        HasUserWaypoint = function() return userWaypoint ~= nil end,
        GetUserWaypoint = function() return userWaypoint end,
        SetUserWaypoint = function(point)
            calls[#calls + 1] = "waypoint"
            userWaypoint = point
        end,
    },
}
local core = {
    private = {},
    character = "player",
    profiles = { localProfile = function() return profile end },
    platform = {
        read = function(_, fn, ...) return fn and fn(...) end,
        inCombat = function() return combat end,
        api = api,
    },
    upgrades = {}, activities = {},
    verified = function() return true end,
    roster = { members = { player = { level = 35 } } },
}
local view = addon.RewardRecipeMaterialsView.new(core, frame(), frame())
local L = addon.L

-- First Aid at 150: the Expert book NPC has coordinates.
view:showSkill(129)
assert(view.trainerMap.shown and not view.openMap.shown, "rank step: Mostra sulla mappa replaces Apri mappa")
assert(view.trainerMap.text == L.experienceZoneMap)
view.trainerMap.click()
assert(table.concat(calls, ",") == "open:1445,point:1445:0.365:0.304,waypoint", table.concat(calls, ","))

-- Our own waypoint is replaced by the next click.
calls = {}
view.trainerMap.click()
assert(table.concat(calls, ",") == "open:1445,point:1445:0.365:0.304,waypoint", table.concat(calls, ","))

-- A player-owned waypoint is preserved: the map opens, nothing is replaced.
reset()
userWaypoint = { uiMapID = 1454, position = { x = 0.5, y = 0.5 } }
view.trainerMap.click()
assert(table.concat(calls, ",") == "open:1445", table.concat(calls, ","))
assert(userWaypoint.uiMapID == 1454)

-- No waypoint where the map refuses one; no action at all in combat.
reset()
canSet = false
view.trainerMap.click()
assert(table.concat(calls, ",") == "open:1445", table.concat(calls, ","))
reset()
combat = true
view.trainerMap.click()
assert(#calls == 0, "no map action in combat")

-- Layout: the button of the place sits inside the card of the step, and
-- nothing in the two panels overlaps at any width.
for _, width in ipairs({ 360, 460, 620 }) do
    view:layout(width)
    local board, rows = view.board, {}
    local function collect(widget)
        local top = widget.shown and (rawget(widget, "points") or {}).TOPLEFT
        if not top or top.relative ~= view.guide then return end
        rows[#rows + 1] = {
            widget = widget, top = -top.y, bottom = -top.y + widget.height,
            left = top.x, right = top.x + widget.width,
        }
        return rows[#rows]
    end
    local action = assert(collect(board.action), "the step has a card")
    local button = assert(collect(view.trainerMap), "the button of the place is on the page")
    rows[#rows] = nil
    assert(button.top >= action.top and button.bottom <= action.bottom, "button inside the card, above and below")
    assert(button.left >= action.left and button.right <= action.right, "button inside the card, on the sides")
    for _, list in ipairs({ board.steps, board.routeRows, board.materialRows }) do
        for _, widget in ipairs(list) do collect(widget) end
    end
    for _, extra in ipairs(board.extras) do collect(extra.widget) end
    collect(board.routeToggle)
    for i = 1, #rows do
        assert(rows[i].right <= width, ("too wide at %d"):format(width))
        for j = i + 1, #rows do
            local a, b = rows[i], rows[j]
            assert(a.bottom <= b.top or b.bottom <= a.top or a.right <= b.left or b.right <= a.left,
                ("overlap at width %d"):format(width))
        end
    end
end

-- Skinning at 75: Thuwd in Orgrimmar, or the trainer of the hearthstone's city.
reset()
view:showSkill(393)
assert(view.trainerMap.shown and not view.openMap.shown)
view.trainerMap.click()
assert(table.concat(calls, ",") == "open:1454,point:1454:0.632:0.453,waypoint", table.concat(calls, ","))
zones[1456] = "Picco del Tuono"
for _, bind in ipairs({ "Picco del Tuono", "Lower Rise" }) do
    reset()
    api.GetBindLocation = function() return bind end
    view:refresh()
    view.trainerMap.click()
    assert(table.concat(calls, ",") == "open:1456,point:1456:0.446:0.429,waypoint", table.concat(calls, ","))
end
-- An inn outside the capitals leaves the documented trainer.
api.GetBindLocation = function() return "Camp Mojache" end
view:refresh()
assert(view.trainerSource.npc == "Thuwd")
api.GetBindLocation = nil
zones[1456] = nil

-- Without a map API neither button shows.
api.OpenWorldMap = nil
view:showSkill(129)
assert(not view.trainerMap.shown and not view.openMap.shown)
-- World of Tools: the place is marked on the client's map before it opens,
-- with a fresh target each time; without the addon nothing is marked.
do
    local seen, timers = {}, {}
    local platform = { api = api, read = core.platform.read, inCombat = core.platform.inCombat }
    local canvas = frame()
    api.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
    api.WorldMapFrame = { GetCanvas = function() return canvas end }
    api.OpenWorldMap = function(map)
        local marker = addon.WorldMap.marker
        seen[#seen + 1] = { map = map, target = marker and marker.target }
    end
    combat = false
    assert(addon.WorldMap.open(platform, 1445))
    assert(seen[1].map == 1445 and not seen[1].target and not addon.WorldMap.marker)

    api.WorldOfToolsAPI = {}
    assert(addon.WorldMap.open(platform, 1445, 36.5, 30.4))
    local first = seen[2].target
    assert(addon.WorldMap.marker._fdjKey and first.mapID == 1445 and first.label == zones[1445])
    assert(math.abs(first.x - 0.365) < 1e-9 and math.abs(first.y - 0.304) < 1e-9)
    assert(addon.WorldMap.open(platform, 1454, nil, nil, "Maestro"))
    local second = seen[3].target
    assert(second ~= first and second.x == 0.5 and second.y == 0.5 and second.label == "Maestro")
    -- An older timer leaves the newer target alone; its own clears it.
    timers[1]()
    assert(addon.WorldMap.marker.target == second)
    timers[2]()
    assert(rawget(addon.WorldMap.marker, "target") == nil and not addon.WorldMap.marker:IsShown())
    combat = true
    assert(not addon.WorldMap.open(platform, 1445) and #seen == 3)
end

-- The step card takes the mouse for its item tooltip: its map buttons must
-- stand above it, or the clicks never reach them.
do
    -- Every guide is laid out by layoutBoard, the Leatherworking batch too.
    local function plain()
        local widget = frame()
        widget.label, widget.remark, widget.facts, widget.lines = frame(), frame(), frame(), {}
        widget.filled, widget.arrow, widget.whyOpen, widget.place = 0, false, false, frame()
        widget.list = {}
        widget.title, widget.meta = frame(), frame()
        widget.facts.list = {}
        widget.arrange, widget.facts.arrange = function() return 20 end, function() return 20 end
        return widget
    end
    local buttons = { frame(), frame(), frame() }
    local board = setmetatable({ buttons = buttons, extras = {}, steps = {}, routeRows = {}, materialRows = {} }, {
        __index = function(self, key)
            rawset(self, key, plain())
            return rawget(self, key)
        end,
    })
    board.zone = { frame = frame(), layout = function() return 20 end }
    board.action.GetFrameLevel = function() return 7 end
    for _, button in ipairs(buttons) do
        button.SetFrameLevel = function(self, level) self.level = level end
    end
    local owner = setmetatable({ guide = frame(), scroll = frame(), follow = frame(), finishLayout = function() end }, {
        __index = addon.RewardRecipeMaterialsView,
    })
    owner.scroll.GetHeight = function() return 400 end
    owner:layoutBoard(board, 500, 0)
    for _, button in ipairs(buttons) do
        assert(button.level and button.level > 7, "map button above the step card")
    end
end

print("PASS Professioni: Mostra sulla mappa apre la zona del maestro e mette il segnalino senza toccare quello del giocatore")
