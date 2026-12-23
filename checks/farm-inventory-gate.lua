local source = assert(arg[1])
local addon = {}
for _, name in ipairs({
    "Base",
    "Locale",
    "Profile",
    "SignalModel",
    "ProfessionAdvice",
    "RewardRecipeMaterials",
}) do
    assert(loadfile(source .. "/" .. name .. ".lua"))("Viperium", addon)
end
local skill = { id = 165, name = "Conciatura", rank = 165, maximum = 225 }
-- Exercise the real view, including card callbacks, with inert game frames and APIs.
unpack = table.unpack or unpack
local function frame()
    local methods = {
        Show = function(self)
            self.shown = true
        end,
        Hide = function(self)
            self.shown = false
        end,
        SetShown = function(self, shown)
            self.shown = shown
        end,
        IsShown = function(self)
            return self.shown
        end,
        SetEnabled = function(self, enabled)
            self.enabled = enabled
        end,
        SetText = function(self, value)
            self.text = value
        end,
        SetTexture = function(self, value)
            self.texture = value
        end,
        GetTexture = function(self)
            return self.texture
        end,
        GetText = function(self)
            return self.text
        end,
        SetAtlas = function(self, value)
            self.atlas = value
        end,
        SetSize = function(self, width, height)
            self.width, self.height = width, height
        end,
        SetWidth = function(self, value)
            self.width = value
        end,
        SetHeight = function(self, value)
            self.height = value
        end,
        SetPoint = function(self, anchor, x, y, offsetX, offsetY)
            if anchor == "TOPLEFT" and type(x) == "number" then
                self.left, self.topOffset = x, y
            end
            if anchor == "TOPLEFT" and y == "TOPLEFT" then
                self.left, self.topOffset = offsetX, offsetY
            end
            if anchor == "CENTER" and (y == "CENTER" or y == "BOTTOMLEFT") then
                self.centerAnchor, self.offsetX, self.offsetY = x, offsetX, offsetY
            end
        end,
        SetVerticalScroll = function(self, value)
            self.scrollY = value
        end,
        Click = function(self)
            self.click(self)
        end,
        SetScript = function(self, key, handler)
            if type(self.scripts) ~= "table" then
                self.scripts = {}
            end
            self.scripts[key] = handler
        end,
        HookScript = function(self, key, handler)
            self:SetScript(key, handler)
        end,
        EnableMouse = function(self, value)
            self.mouseEnabled = value
        end,
        StartMoving = function(self)
            self.moving = true
        end,
        StopMovingOrSizing = function(self)
            self.moving = false
        end,
        GetCenter = function(self)
            return self.centerX, self.centerY
        end,
        GetWidth = function()
            return 500
        end,
        GetHeight = function()
            return 500
        end,
        GetStringHeight = function()
            return 20
        end,
        GetVerticalScroll = function(self)
            return tonumber(self.scrollY) or 0
        end,
    }
    methods.CreateTexture = function(self, _, layer)
        local texture = frame()
        local textures = rawget(self, "textures") or {}
        self.textures = textures
        if layer then
            textures[layer] = texture
        end
        return texture
    end
    return setmetatable({ shown = true }, {
        __index = function(_, key)
            if key ~= "batchColumns" then
                return methods[key] or function() end
            end
        end,
    })
end

CreateFrame = function(kind, _, _, template)
    local widget = frame()
    if kind == "ScrollFrame" and template == "UIPanelScrollFrameTemplate" then
        widget.ScrollBar = frame()
    end
    return widget
end
UIParent = frame()
local function surface(_, click)
    local widget = frame()
    widget.click, widget.fill = click, frame()
    return widget
end
addon.Theme = {
    surface = surface,
    plate = frame,
    rectangle = frame,
    label = frame,
    colors = { selected = {}, surface = {} },
    button = function(_, _, _, _, click)
        return surface(nil, click)
    end,
    setText = function(widget, value)
        widget:SetText(value)
    end,
}
-- The restyled Professioni page uses more theme helpers: inert frames.
local function inert()
    local widget = surface()
    for _, key in ipairs({
        "title",
        "count",
        "body",
        "header",
        "label",
        "value",
        "meta",
        "caption",
        "edge",
        "lip",
    }) do
        widget[key] = frame()
    end
    widget.buttons, widget.select, widget.rename = {}, function() end, function() end
    return widget
end
addon.Theme.hex = function()
    return {}
end
addon.Theme.font = function(region)
    return region
end
addon.Theme.styleButton = function(control)
    return control
end
addon.Theme.buttonStyles = setmetatable({}, {
    __index = function()
        return {}
    end,
})
addon.Theme.chipStyles = setmetatable({}, {
    __index = function()
        return { {}, {}, {} }
    end,
})
setmetatable(addon.Theme, {
    __index = function()
        return inert
    end,
})
setmetatable(addon.Theme.colors, {
    __index = function()
        return {}
    end,
})
addon.Widgets = {
    display = function(value)
        return value
    end,
    itemIcon = function(parent)
        parent.itemIcon = frame()
    end,
    setItem = function(row, id)
        row.itemID = id
    end,
}
addon.NameCatalog = { zoneName = function() end, itemName = function() end }
assert(loadfile(source .. "/WorldMap.lua"))("Viperium", addon)
assert(loadfile(source .. "/RewardRecipeMaterialsView.lua"))("Viperium", addon)
local faction, verified = "Horde", true
local core = {
    private = {
        farmMissing = function()
            return ""
        end,
    },
    character = "player",

    platform = {
        read = function(_, fn, ...)
            return fn and fn(...)
        end,
        api = {
            UnitFactionGroup = function()
                return faction
            end,
            GetItemCount = function()
                return 0
            end,
        },
    },
    upgrades = {},
    activities = {},
    verified = function()
        return verified
    end,
}
addon.Theme.colors.gold = {}
addon.ProfileReader = {}
if
    arg[2] == "guidami-preference"
    or arg[2] == "guidami-minimap"
    or arg[2] == "guidami-overlay"
    or arg[2] == "guidami-world-map"
then
    addon.Theme.icon = function(parent, name, size)
        local texture = parent:CreateTexture(nil, "ARTWORK")
        texture:SetSize(size, size)
        texture.artwork = name
        return texture
    end
    addon.Widgets.checkbox = function(_, _, _, onChange)
        local control = surface(nil, function(self)
            self.checked = not self.checked
            onChange(self.checked)
        end)
        control.SetChecked = function(self, checked)
            self.checked = checked
        end
        return control
    end
    -- The restyled Options page: switches toggle on click; other theme
    -- helpers are inert frames.
    addon.Theme.toggle = function(_, onChange)
        local control = surface(nil, function(self)
            self.checked = not self.checked
            onChange(self.checked)
        end)
        control.SetChecked = function(self, checked)
            self.checked = checked
        end
        return control
    end
    addon.Theme.sizes = { gap = 14, padX = 24, panelPadding = 12 }
    addon.Theme.colors.goldTitle, addon.Theme.colors.muted = {}, {}
    setmetatable(addon.Theme, {
        __index = function()
            return surface
        end,
    })
    assert(loadfile(source .. "/ReleaseView.lua"))("Viperium", addon)
end
for _, name in ipairs({ "Store", "MemberProfiles", "RecipeReader", "Upgrades", "GuidamiFrame", "UI" }) do
    assert(loadfile(source .. "/" .. name .. ".lua"))("Viperium", addon)
end
addon.Theme.setIcon = function() end
core.state = "authorized"
core.ready = function()
    return true
end
core.platform.time = function()
    return 100
end
local ui = setmetatable({
    core = core,
    frame = frame(),
    page = "overview",
    settingsSelected = false,
    admin = { refreshAccess = function() end },
    refreshNavigation = function() end,
    loading = { set = function() end },
    body = frame(),
    summary = frame(),
    adminStatus = frame(),
    action = frame(),
    discovery = frame(),
    equipCheckButton = frame(),
    summaryScroll = frame(),
    arrangeSummary = function() end,
    heading = frame(),
    pageAccent = frame(),
    pageIcon = frame(),
    applyWindowBounds = function() end,
}, addon.UI)

for _, name in ipairs({ "Platform", "ContainerReader", "TrainingReader", "Private" }) do
    assert(loadfile(source .. "/" .. name .. ".lua"))("Viperium", addon)
end
local main, alt = "Player-1-AAAA", "Player-1-BBBB"
local owner, now = main, 100
local bankOpen, mailOpen = false, false
local bagCount, bankCount, mailCount, totalMail = 0, 0, 0, 0
local partialBank, partialMail = false, false
local api = core.platform.api
api.GetServerTime = function()
    return now
end
api.GetTime = api.GetServerTime
api.GetCurrentRegion = function()
    return 1
end
api.UnitGUID = function()
    return owner
end
api.Enum = {
    BankType = { Character = 0 },
    BagIndex = {
        Backpack = 0,
        Bag_1 = 1,
        Bag_2 = 2,
        Bag_3 = 3,
        Bag_4 = 4,
        CharacterBankTab_1 = 6,
        CharacterBankTab_9 = 14,
    },
}
api.C_Bank = {
    CanViewBank = function()
        assert(bankOpen)
        return true
    end,
    FetchPurchasedBankTabIDs = function()
        return { 6 }
    end,
}
api.C_Container = {
    GetContainerNumSlots = function(id)
        if id == 6 then
            assert(bankOpen)
            return not partialBank and 1 or nil
        end
        return id == 0 and 1 or 0
    end,
    GetContainerItemInfo = function(id)
        local count = id == 6 and bankCount or (id == 0 and bagCount or 0)
        if count > 0 then
            return { itemID = 4234, stackCount = count }
        end
    end,
}
api.GetInboxNumItems = function()
    assert(mailOpen)
    return mailCount > 0 and 1 or 0, totalMail
end
api.GetInboxHeaderInfo = function()
    assert(mailOpen)
    return nil, nil, "Sender", "Materials", 0, 0, 10, 1
end
api.HasInboxItem = function(_, slot)
    return slot == 4
end
api.GetInboxItem = function()
    if not partialMail then
        return "Heavy Leather", 4234, 0, mailCount
    end
end
local activeCalls = 0
local function unexpected()
    activeCalls = activeCalls + 1
    error("Unexpected active or network operation")
end
api.CheckInbox, api.TakeInboxItem, api.SendMail = unexpected, unexpected, unexpected
api.C_Bank.FetchDepositedMoney = unexpected

core.platform = addon.Platform.new(api)
core.db = assert(addon.Store.open({ schemaVersion = 2, ["local"] = {}, guilds = {} }))
core.identity = { key = "guild", guid = main }
core.profiles = {
    localProfile = function()
        return { professions = { values = { skill } } }
    end,
}
core.roster = { members = { [main] = { level = 40 }, [alt] = { level = 40 } } }
local function enter()
    core.character = owner
    core.private = addon.Private.new(core.platform, core.db["local"])
    core.private:enter()
    -- These schedules are unrelated to inventory and use APIs outside this fixture.
    core.private.due.money, core.private.due.spells, core.private.due.reputation = nil, nil, nil
    ui.page, ui.activeView, ui.rewardRecipeMaterials = "overview", nil, nil
    ui:navigate("rewardRecipeMaterials")
    return ui.activeView
end
local view = enter()
assert(view.tabs[1]:IsShown(), "unread reserves do not hide known professions")
local function assertFarmReads(bags, bank, mail)
    local states = core.private:farmDiagnosticStates()
    assert(states.bags == bags and states.bank == bank and states.mailbox == mail)
end
assertFarmReads("first-read", "first-read", "first-read")
local function tick()
    now = now + 2
    core.private:tick()
    ui:refresh()
end
local function openBank()
    bankOpen = true
    core.private:bank(true)
end
local function inbox(event)
    mailOpen = event ~= "MAIL_CLOSED"
    core.private:mailbox(event)
end
local function inventory()
    return core.private:record().farmInventory
end
tick()
assert(inventory().bags and next(inventory().bags.containers[0].slots) == nil)
assert(not view.choiceMessage.text:find("borse", 1, true))
partialBank = true
openBank()
tick()
assert(not inventory().bank)
assertFarmReads("complete", "partial", "first-read")
partialBank = false
core.private:dirty("bank")
tick()
assert(inventory().bank and next(inventory().bank.containers[6].slots) == nil)
bankOpen = false
core.private:bank(false)
inbox("MAIL_SHOW")
tick()
assert(not inventory().mailbox and view.tabs[1]:IsShown())
totalMail = 1
inbox("MAIL_INBOX_UPDATE")
tick()
assert(not inventory().mailbox and view.tabs[1]:IsShown(), "exhausted inbox does not prevent access")
assertFarmReads("complete", "complete", "partial")
totalMail = 0
inbox("MAIL_INBOX_UPDATE")
tick()
assert(next(inventory().mailbox.slots) == nil and view.tabs[1]:IsShown())
view.tabs[1]:Click()
assert(view.guide:IsShown())

mailCount, totalMail = 5, 1
inbox("MAIL_INBOX_UPDATE")
tick()
assert(inventory().mailbox.slots[4].count == 5)
local before = inventory().mailbox
partialMail, bagCount = true, 1
core.private:dirty("bags")
inbox("MAIL_INBOX_UPDATE")
tick()
assert(inventory().mailbox == before and inventory().bags.containers[0].slots[1].count == 1)
assert(core.private:record().farmPending.mailbox and not core.private:farmWithdrawal(core.private:record()))
assert(view.guide:IsShown(), "a prior complete read must keep the guide accessible")
partialMail, bagCount, mailCount, totalMail = false, 5, 0, 0
inbox("MAIL_INBOX_UPDATE")
tick()
assert(inventory().bags.containers[0].slots[1].count == 5 and next(inventory().mailbox.slots) == nil)
inbox("MAIL_CLOSED")

openBank()
tick()
bagCount, bankCount = 2, 3
core.private:dirty("bank")
core.private:dirty("bags")
tick()
assert(inventory().bags.containers[0].slots[1].count == 2)
assert(inventory().bank.containers[6].slots[1].count == 3)
bagCount, bankCount = 4, 1
core.private:dirty("bags")
core.private:dirty("bank")
bankOpen = false
core.private:bank(false)
tick()
assert(inventory().bags.containers[0].slots[1].count == 4)
assert(inventory().bank.containers[6].slots[1].count == 3)
assert(enter().tabs[1]:IsShown(), "an unresolved transfer does not close the gate after relog")
tick()
assert(inventory().bags.containers[0].slots[1].count == 4)
openBank()
tick()
assert(inventory().bags.containers[0].slots[1].count == 4)
assert(inventory().bank.containers[6].slots[1].count == 1)
bankOpen = false
core.private:bank(false)
assert(enter().tabs[1]:IsShown(), "relogin with saved complete snapshots")
owner = alt
assert(enter().tabs[1]:IsShown() and core.private:farmMissing() == "bags,bank,mailbox")
owner = main
assert(enter().tabs[1]:IsShown())
assert(activeCalls == 0)
print(
    "PASS FARM-01 optional reserve reads, complete empty, partial/exhausted, transfers, relog, character isolation"
)

-- FARM-03A exercises the normal profession chooser and the same private
-- readers, with no game actions available in the simulated client.
assert(loadfile(source .. "/FarmLeatherworkingSlice.lua"))("Viperium", addon)
assert(loadfile(source .. "/FarmZoneMap.lua"))("Viperium", addon)
api.GetItemCount, api.CheckInbox, api.TakeInboxItem = unexpected, unexpected, unexpected
local wardrobe = {
    [0] = {
        { itemID = 4304, stackCount = 100 },
        { itemID = 4291, stackCount = 80 },
    },
    [6] = { { itemID = 4304, stackCount = 50 } },
}
api.C_Container.GetContainerNumSlots = function(id)
    return id == 0 and 2 or id == 6 and 1 or 0
end
api.C_Container.GetContainerItemInfo = function(id, slot)
    return wardrobe[id] and wardrobe[id][slot]
end
local skinning = { id = 393, name = "Scuoiatura", rank = 220, maximum = 300 }
local profile = { professions = { values = { skill, skinning } } }
core.profiles.localProfile = function()
    return profile
end
core.roster.members[main].level = 44
skill.rank = 205
core.activities.professionOwner = main
local pants = {
    id = 10548,
    difficulty = "optimal",
    skillUpConfirmed = true,
    gates = "clear",
    materials = {
        { quantity = 14, options = { { id = 4304 } } },
        { quantity = 4, options = { { id = 4291 } } },
    },
}
core.activities.professionRecipes = { [165] = { rank = 205, maximum = 225, recipes = { pants } } }
view = enter()
tick()
assert(#view.skills == 1 and view.tabs[1].label.text == "Conciatura e Scuoiatura")
assert(view.tabs[1].ranks[2].label.text:find("220/300", 1, true))
view.tabs[1]:Click()
local farm = assert(view.farmingPanel)
assert(farm.frame:IsShown() and not view.legacyGuide:IsShown())
assert(farm.toggle.text == "Guidami" and farm.action:IsShown())
assert(farm.action.label.text:find("Raccogli 180 × Thick Leather", 1, true))
assert(not farm.mapButtons[1]:IsShown())
-- Exercise a narrower content area than the standard 840px guide window.
view:layout(300)
assert(farm.action.topOffset < 0 and farm.action.height >= 76)
assert(farm.action.topOffset - farm.action.height > farm.toggle.topOffset)
assert(farm.toggle.topOffset > farm.routeRows[1].topOffset and view.scroll:GetVerticalScroll() == 0)
assert(farm.batchSummary:IsShown() and farm.batchSummary.text:find("280 × Thick Leather", 1, true))
assert(not farm.routeRows[1].label.text:find("205–225", 1, true))
if arg[2] == "guidami-minimap" or arg[2] == "guidami-overlay" or arg[2] == "guidami-world-map" then
    Minimap = frame()
    ui:attachMinimap()
    assert(ui.minimap and not ui.guidamiMinimap)
end
view.scroll:SetVerticalScroll(0)
local metrics = assert(view.farmMetrics)
-- The action is already visible in consultation. Enabling guidance replans
-- without recording a step when the recommendation stays the same.
assert(metrics.steps == 0 and metrics.replans == 0)
farm.toggle:Click()
assert(metrics.steps == 0 and metrics.replans == 1)
assert(farm.toggle.text == "Smetti di guidarmi")
farm.toggle:Click()
assert(farm.toggle.text == "Guidami")
assert(metrics.steps == 0 and metrics.replans == 1)
view.back:Click()
view.tabs[1]:Click()
assert(farm.toggle.text == "Guidami")
farm.toggle:Click()
assert(farm.toggle.text == "Smetti di guidarmi")
assert(
    farm.action.label.text:find("Raccogli 180 × Thick Leather · Feralas", 1, true),
    farm.action.label.text
)
assert(metrics.steps == 0 and metrics.replans == 2)
assert(farm.action.itemID == 4304 and view.scroll:GetVerticalScroll() == 0)
assert(farm.action.detail.text:find("In borsa: 100", 1, true))
local mapButton = farm.mapButtons[1]
assert(mapButton.text:find("Apri mappa", 1, true))
-- The map action stays inside the action card, in the path column, at any width.
for _, width in ipairs({ 620, 300 }) do
    view:layout(width)
    assert(mapButton.left > 0 and mapButton.left + mapButton.width <= farm.pathBox.width)
    assert(
        mapButton.topOffset < farm.action.topOffset
            and mapButton.topOffset - mapButton.height > farm.action.topOffset - farm.action.height
    )
end
assert(not farm.progressTrack:IsShown() and farm.routeRows[1].topOffset < farm.action.topOffset)
assert(farm.routeToggle:IsShown())
local shortRoute, currentAction = farm.routeRows[1].label.text, farm.action.label.text
local viewport = view.scroll:GetHeight()
view.scroll.GetHeight = function()
    return viewport
end
viewport = 180
view.scroll.scripts.OnSizeChanged(view.scroll, 620)
farm.routeToggle:Click()
assert(farm.routeRows[2]:IsShown() and farm.action.label.text == currentAction)
assert(view.scroll.ScrollBar:IsShown() and view.contentHeight > viewport)
view.scroll:SetVerticalScroll(90)
view.scroll.scripts.OnSizeChanged(view.scroll, 620)
assert(view.scroll:GetVerticalScroll() == 90)
viewport = 10000
view.scroll.scripts.OnSizeChanged(view.scroll, 620)
assert(not view.scroll.ScrollBar:IsShown() and view.scroll:GetVerticalScroll() == 0)
assert(metrics.steps == 0 and metrics.replans == 3)
farm.routeToggle:Click()
assert(farm.routeRows[1].label.text == shortRoute and not farm.routeRows[2]:IsShown())
assert(metrics.steps == 0 and metrics.replans == 4)
if arg[2] == "guidami-route-scroll" then
    viewport = 700
    profile.professions.values = {
        skill,
        skinning,
        { id = 129, name = "Primo Soccorso", rank = 25, maximum = 75 },
        { id = 185, name = "Cucina", rank = 25, maximum = 75 },
    }
    view.back:Click()
    view.scroll.scripts.OnSizeChanged(view.scroll, 780)
    assert(
        #view.skills == 3 and not view.scroll.ScrollBar:IsShown() and view.scroll:GetVerticalScroll() == 0,
        ("%d / %s / %d / %d"):format(
            #view.skills,
            tostring(view.scroll.ScrollBar:IsShown()),
            view.scroll:GetVerticalScroll(),
            view.contentHeight
        )
            .. " / "
            .. view.scroll:GetHeight()
    )
    for index, profession in ipairs(view.skills) do
        if profession.id == 165 then
            view.tabs[index]:Click()
            break
        end
    end
    assert(view.selectedSkill == 165)
    viewport = 180
    view.scroll.scripts.OnSizeChanged(view.scroll, 620)
    farm.routeToggle:Click()
    assert(farm.routeRows[2]:IsShown() and view.scroll.ScrollBar:IsShown())
    view.back:Click()
    viewport = 700
    view.scroll.scripts.OnSizeChanged(view.scroll, 780)
    assert(
        #view.skills == 3 and not view.scroll.ScrollBar:IsShown() and view.scroll:GetVerticalScroll() == 0,
        ("%d / %s / %d / %d"):format(
            #view.skills,
            tostring(view.scroll.ScrollBar:IsShown()),
            view.scroll:GetVerticalScroll(),
            view.contentHeight
        )
            .. " / "
            .. view.scroll:GetHeight()
    )
    print("PASS Professions: three cards, real overflow, expansion, resize and return")
    return
end
view.scroll.GetHeight = nil
print("PASS Professions layout: side and stacked map buttons, current action and expandable route")

local artReads, artAvailable, artMap = 0, false
local waypoint = { map = 1454, x = 0.25, y = 0.60 }
local tracking = { quest = 123 }
api.C_Map = {
    GetMapArtLayers = function(map)
        assert(map == 1444 or map == 1411 or map == 1412 or map == 1413 or map == 1441 or map == 1449)
        artMap = map
        artReads = artReads + 1
        if artAvailable then
            return { { layerWidth = 700, layerHeight = 400, tileWidth = 256, tileHeight = 256 } }
        end
    end,
    GetMapArtLayerTextures = function(map, layer)
        assert(map == artMap and layer == 1)
        return { 101, 102, 103, 104, 105, 106 }
    end,
    GetPlayerMapPosition = unexpected,
    GetBestMapForUnit = unexpected,
    SetUserWaypoint = unexpected,
    ClearUserWaypoint = unexpected,
    GetUserWaypoint = function()
        return waypoint
    end,
}
api.C_SuperTrack = { SetSuperTrackedUserWaypoint = unexpected, SetSuperTrackedQuestID = unexpected }
api.OpenWorldMap = unexpected

if arg[2] == "objective" then
    local function expectGathering(remaining)
        local step = view.farmDiagnostic
        local destination = assert(farm.zoneCandidates and farm.zoneCandidates[1])
        assert(step.mode == "on" and step.action == "gather" and step.item == destination.material)
        assert(
            destination.map == 1444 and destination.npc == 5292 and destination.npcName == "Feral Scar Yeti"
        )
        assert(step.item == 4304 and destination.materialName == "Thick Leather")
        assert(step.left == remaining and farm.zoneRemaining == remaining)
        assert(
            farm.action.label.text:find(
                ("Raccogli %d × Thick Leather · Feralas"):format(remaining),
                1,
                true
            )
        )
    end

    -- The entry point above activates Guidami through the profession card.
    expectGathering(180)
    wardrobe[0][1].stackCount = 101
    core.private:dirty("bags")
    tick()
    expectGathering(179)

    wardrobe[0][1].stackCount = 280
    core.private:dirty("bags")
    tick()
    assert(view.farmDiagnostic.mode == "on" and view.farmDiagnostic.action == "craft")
    assert(farm.action.label.text == "Crea 20 × Nightscape Pants")
    assert(not farm.zoneCandidates and not farm.zoneRemaining)

    farm.toggle:Click()
    assert(view.farmDiagnostic.mode == "off" and not view.farmingEnabled)
    assert(not farm.zoneCandidates and not farm.mapButtons[1]:IsShown())
    local report = addon.RewardRecipeMaterialsView.farmingDiagnostic(core, profile, view)
    assert(report:find("mode=off", 1, true) and report:find("action=none reason=consultation", 1, true))
    assert(ui.activeView == view and artReads == 0 and activeCalls == 0)
    print("PASS Guidami objective data: activate, update from bags, advance to craft, clear on stop")
    return
end

assert(farm.mapButtons[1]:IsShown() and not farm.zone and artReads == 0)
farm.mapButtons[1]:Click()
local zone = assert(farm.zone)
local mapTop = zone.frame.topOffset
assert(zone.frame:IsShown() and zone.note.text:find("Mappa non disponibile", 1, true))
assert(zone.caption.text:find("180", 1, true) and artReads == 1)
assert(zone.icon.atlas == "QuestNormal")
farm.mapButtons[1]:Click()
assert(not zone.frame:IsShown())
api.GetItemIcon = function(id)
    if id == 4304 then
        return 24304
    end
end
artAvailable = true
farm.mapButtons[1]:Click()
assert(zone.frame:IsShown() and not zone.artReady and zone.note.text:find("Caricamento mappa", 1, true))
assert(zone.icon.texture == 24304)
assert(zone.tiles[1].texture == 101 and zone.tiles[6].texture == 106 and artReads == 2)
for _, tile in ipairs(zone.tiles) do
    tile.IsObjectLoaded = function()
        return true
    end
end
zone.frame.scripts.OnUpdate(zone.frame, 0.1)
assert(zone.artReady and zone.note.text:find("Feral Scar Yeti", 1, true) and not zone.frame.scripts.OnUpdate)

local updates = 0
local coverage = addon.FarmLeatherworkingSlice.coverage
addon.FarmLeatherworkingSlice.coverage = function(...)
    updates = updates + 1
    return coverage(...)
end
for _ = 1, 15 do
    ui:refresh()
end
assert(updates == 0, "unchanged refreshes must not replan")

if arg[2] == "guidami-world-map" then
    local callbacks, mapID, hooks = {}, 1444, 0
    api.EventRegistry = {
        RegisterCallback = function(_, event, callback)
            assert(not callbacks[event])
            callbacks[event] = callback
        end,
    }
    local map, container = frame(), frame()
    map.GetMapID = function()
        return mapID
    end
    map.GetCanvasContainer = function()
        return container
    end
    map.GetFrameLevel = function()
        return 20
    end
    map.OnMapChanged = function() end
    map.AcquirePin, map.AddDataProvider = unexpected, unexpected
    api.hooksecurefunc = function(target, method, callback)
        assert(target == map and method == "OnMapChanged")
        hooks = hooks + 1
        target[method] = callback
    end
    core.build = { project = addon.project, build = "71542" }
    ui:refreshGuidamiWorldMap(view)
    assert(not ui.guidamiWorldMap)
    api.WorldMapFrame = map
    callbacks.WorldMapOnShow()
    local indicator = assert(ui.guidamiWorldMap)
    assert(indicator:IsShown() and indicator.detail.text:find("180 × Thick Leather", 1, true))
    assert(hooks == 1 and not addon.releaseBlocked)

    mapID = 1413
    map:OnMapChanged()
    assert(not indicator:IsShown())
    mapID = 1444
    map:OnMapChanged()
    assert(indicator:IsShown() and ui.guidamiWorldMap == indicator and hooks == 1)
    map:Hide()
    callbacks.WorldMapOnHide()
    assert(not indicator:IsShown())
    map:Show()
    callbacks.WorldMapOnShow()
    assert(indicator:IsShown())

    core.build.build = "71543"
    ui:refreshGuidamiWorldMap(view)
    assert(not indicator:IsShown() and farm.mapButtons[1]:IsShown() and zone.frame:IsShown())
    core.build.build = "71542"
    wardrobe[0][1].stackCount = 101
    core.private:dirty("bags")
    tick()
    assert(indicator:IsShown() and indicator.detail.text:find("179 × Thick Leather", 1, true))

    farm.toggle:Click()
    assert(not indicator:IsShown())
    farm.toggle:Click()
    assert(indicator:IsShown())
    core.settings = core.db["local"]
    core.release = {
        current = { text = "test" },
        mode = "D",
        canInspect = function()
            return false
        end,
    }
    ui:toggle()
    local hud, minimap = assert(ui.guidamiObjective), assert(ui.guidamiMinimap)
    assert(not ui.frame:IsShown() and map:IsShown() and indicator:IsShown())
    assert(minimap:IsShown() and hud:IsShown() and hud.progress.text == "Feral Scar Yeti · 101/280")

    wardrobe[0][1].stackCount = 280
    core.private:dirty("bags")
    now = now + 2
    assert(core.private:tick())
    ui:refresh(true)
    assert(not ui.frame:IsShown() and map:IsShown() and not indicator:IsShown())
    assert(hud:IsShown() and hud.title.text == "Crea 20 × Nightscape Pants" and not hud.progress:IsShown())
    assert(minimap:IsShown() and core.settings.guidamiEnabled ~= false)

    ui:toggle()
    ui.releaseNotices = function() end
    ui.settingsButton = surface()
    ui:navigate("options")
    assert(hud:IsShown())
    ui.activeView.guidamiPreference:Click()
    assert(
        not indicator:IsShown() and not hud:IsShown() and not minimap:IsShown() and not farm.toggle:IsShown()
    )
    assert(not view.farmingEnabled and map:IsShown())
    assert(ui.guidamiWorldMap == indicator and hooks == 1 and activeCalls == 0)
    assert(api.C_Map.GetUserWaypoint() == waypoint and tracking.quest == 123)
    print(
        "PASS Guidami world map: one zone label, fallback, closed-guide HUD craft transition, OFF and no tracking writes"
    )
    return
end

if arg[2] == "guidami-overlay" then
    local minimapButton = assert(ui.guidamiMinimap)
    assert(not ui.guidamiObjective)
    local background, ring, art =
        minimapButton.textures.BACKGROUND, minimapButton.textures.OVERLAY, minimapButton.textures.ARTWORK
    assert(minimapButton.width == 31 and minimapButton.height == 31)
    assert(
        background.width == 20
            and background.height == 20
            and background.left == 7
            and background.topOffset == -5
    )
    assert(background.texture == ui.minimap.textures.BACKGROUND.texture)
    assert(ring.width == 53 and ring.height == 53 and ring.texture == ui.minimap.textures.OVERLAY.texture)
    assert(
        art.width == 17 and art.height == 17 and art.artwork == "crafting" and art.centerAnchor == background
    )
    local function expectRim(width, height)
        assert(minimapButton.centerAnchor == Minimap and ui.minimap.centerAnchor == Minimap)
        local x, y = minimapButton.offsetX + 1.5, minimapButton.offsetY + 0.5
        assert(math.abs((x / (width / 2 + 5)) ^ 2 + (y / (height / 2 + 5)) ^ 2 - 1) < 0.00001)
        assert((x - ui.minimap.offsetX) ^ 2 + (y - ui.minimap.offsetY) ^ 2 > 30 ^ 2)
    end
    expectRim(500, 500)
    Minimap.GetWidth = function()
        return 160
    end
    Minimap.GetHeight = function()
        return 160
    end
    Minimap.scripts.OnSizeChanged()
    expectRim(160, 160)

    local width, height = 1000, 800
    UIParent.GetWidth = function()
        return width
    end
    UIParent.GetHeight = function()
        return height
    end
    UIParent.GetCenter = function()
        return width / 2, height / 2
    end
    core.settings = core.db["local"]
    core.release = {
        current = { text = "test" },
        mode = "D",
        canInspect = function()
            return false
        end,
    }
    -- The Guidami window (GuidamiFrame.lua) moves by its header only, saves
    -- its place, size and collapsed state per character, and re-clamps on
    -- screen changes. Positions are the TOP anchor's offsets from the screen
    -- center (card.anchorX/anchorY), saved as screen fractions.
    ui:toggle()
    local card = assert(ui.guidamiObjective)
    local handle = assert(card.header)
    assert(handle.mouseEnabled and not handle.scripts.OnClick and not (card.scripts or {}).OnDragStart)
    -- Default place: right side, left of the minimap/tracker column, below the buffs.
    assert(card.width == 290 and card.anchorX == (1000 - 290) / 2 - 250 and card.anchorY == 400 - 230)
    handle.scripts.OnDragStart()
    assert(card.moving and card.dragging)
    card.centerX, card.centerY = 800, 600
    local oldX = card.anchorX
    ui:refreshGuidamiObjective(view)
    assert(card.moving and card.anchorX == oldX)
    handle.scripts.OnDragStop()
    assert(not card.moving and not card.dragging)
    assert(core.settings.guidamiObjectivePosition == nil, "the place is per character")
    local saved = assert(core.private:record().guidami)
    local expectedTop = (600 + card.shownHeight / 2 - 400) / 800
    assert(saved.x == 0.3 and math.abs(saved.y - expectedTop) < 1e-9)
    assert(card.anchorX == 300 and math.abs(card.anchorY - math.min(400, expectedTop * 800)) < 1e-9)
    -- Resize from the corner: bounds apply, the size is saved.
    card.grip.scripts.OnMouseDown(card.grip, "LeftButton")
    assert(card.sizing)
    card.grip.scripts.OnMouseUp(card.grip)
    assert(not card.sizing and saved.width == 460 and saved.height == 420 and card.width == 460)
    -- Collapse to one line and back.
    local full = card.shownHeight
    addon.GuidamiFrame.toggleCollapsed(card)
    assert(saved.collapsed == true and card.shownHeight == 26 + 38 and card.height == card.shownHeight)
    addon.GuidamiFrame.toggleCollapsed(card)
    assert(saved.collapsed == nil and card.shownHeight == full)
    saved.width = 290
    width, height = 360, 360
    card.scripts.OnEvent(card, "DISPLAY_SIZE_CHANGED")
    local clampedX, clampedY = card.anchorX, card.anchorY
    assert(clampedX == 35 and clampedY <= 180 and clampedY - card.shownHeight >= -180)
    card:Hide()
    ui.guidamiObjective = nil -- a fresh session restores the place from the character record
    ui:refreshGuidamiObjective(view)
    card = assert(ui.guidamiObjective)
    assert(card.anchorX == clampedX and card.anchorY == clampedY)
    print("PASS Guidami placement: minimap rim at both sizes, drag handle, reload and screen clamp")
    assert(card:IsShown() and card.title.text:find("Thick Leather · Feralas", 1, true))
    view:previewItemInfoUpdated(4304)
    assert(card.progress.text == "Feral Scar Yeti · 100/280" and card.icon.texture == 24304)

    local function changeBags(count)
        wardrobe[0][1].stackCount = count
        core.private:dirty("bags")
        ui:refresh(true)
        now = now + 2
        assert(core.private:tick())
        ui:refresh(true)
        assert(not ui.frame:IsShown() and ui.activeView == view)
    end
    changeBags(101)
    assert(card.progress.text == "Feral Scar Yeti · 101/280" and card.title.text:find("179", 1, true))
    local refreshes = updates
    ui:refresh()
    assert(updates == refreshes)

    minimapButton.scripts.OnClick(minimapButton)
    assert(not card:IsShown())
    minimapButton.scripts.OnClick(minimapButton)
    assert(card:IsShown() and updates == refreshes)
    minimapButton.scripts.OnClick(minimapButton)
    changeBags(280)
    assert(not card:IsShown() and updates == refreshes)
    minimapButton.scripts.OnClick(minimapButton)
    assert(card:IsShown() and card.title.text == "Crea 20 × Nightscape Pants")
    assert(not card.progress:IsShown() and not ui.frame:IsShown())

    ui:toggle()
    assert(not card:IsShown())
    core.settings = core.db["local"]
    ui.releaseNotices = function() end
    ui.settingsButton = surface()
    ui:navigate("options")
    local preference = assert(ui.activeView.guidamiPreference)
    assert(card:IsShown())
    preference:Click()
    assert(not card:IsShown() and not minimapButton:IsShown() and not view.farmingEnabled)
    preference:Click()
    assert(not card:IsShown() and not view.farmingEnabled)
    print("PASS Guidami overlay: closed guide, observed progress, craft, minimap pause/resume and OFF")
    return
end

if arg[2] == "guidami-minimap" then
    local minimapButton = assert(ui.guidamiMinimap)
    assert(minimapButton:IsShown())
    assert(farm.action.label.text:find("180 × Thick Leather", 1, true))
    local selection, action = view.selectedSkill, farm.action.label.text
    core.release = {
        current = { text = "test" },
        mode = "D",
        canInspect = function()
            return false
        end,
    }
    ui:toggle()
    assert(not ui.frame:IsShown())
    minimapButton.scripts.OnClick(minimapButton)
    assert(not view.farmingEnabled and minimapButton:IsShown() and not zone.frame:IsShown())
    minimapButton.scripts.OnClick(minimapButton)
    assert(view.farmingEnabled and minimapButton:IsShown() and not ui.frame:IsShown())
    assert(view.selectedSkill == selection and farm.action.label.text == action and updates == 0)

    ui:toggle()
    assert(ui.activeView == view and farm.action.label.text == action)
    wardrobe[0][1].stackCount = 280
    core.private:dirty("bags")
    tick()
    assert(farm.action.label.text == "Crea 20 × Nightscape Pants" and minimapButton:IsShown())

    core.settings = core.db["local"]
    ui.releaseNotices = function() end
    ui.settingsButton = surface()
    ui:navigate("options")
    local preference = assert(ui.activeView.guidamiPreference)
    preference:Click()
    assert(not view.farmingEnabled and not minimapButton:IsShown() and not farm.toggle:IsShown())
    minimapButton.scripts.OnClick(minimapButton)
    assert(not view.farmingEnabled)
    preference:Click()
    assert(minimapButton:IsShown() and not view.farmingEnabled)
    addon.debugBuild = false
    ui:refreshGuidamiMinimap(view)
    assert(not minimapButton:IsShown())
    print(
        "PASS Guidami minimap: explicit start, pause/resume closed without replan, next step, OFF/ON and normal guard"
    )
    return
end

if arg[2] == "guidami-preference" then
    core.settings = core.db["local"]
    core.release = {
        current = { text = "test" },
        mode = "D",
        canInspect = function()
            return false
        end,
    }
    ui.releaseNotices = function() end
    ui.settingsButton = surface()

    ui:navigate("options")
    local preference = assert(ui.activeView.guidamiPreference)
    assert(core.settings.guidamiEnabled == nil and preference.checked)
    assert(view.farmingEnabled and zone.frame:IsShown() and not view.pane:IsShown())
    preference:Click()
    assert(core.settings.guidamiEnabled == false and not view.farmingEnabled and not view.farmDiagnostic)
    assert(not zone.frame:IsShown() and not farm.toggle:IsShown() and not farm.mapButtons[1]:IsShown())

    -- Restore the persisted preference into a fresh view of Professioni.
    view = enter()
    view.tabs[1]:Click()
    farm = assert(view.farmingPanel)
    assert(not farm.toggle:IsShown() and not view.farmingEnabled)
    farm.toggle:Click()
    assert(not view.farmingEnabled)

    ui:navigate("options")
    assert(not preference.checked)
    preference:Click()
    assert(core.settings.guidamiEnabled == true and not view.farmingEnabled)
    ui:navigate("rewardRecipeMaterials")
    assert(farm.toggle:IsShown() and farm.toggle.text == "Guidami" and not view.farmingEnabled)
    farm.toggle:Click()
    assert(view.farmingEnabled and farm.toggle.text == "Smetti di guidarmi")

    addon.debugBuild = false
    pants.name = "Nightscape Pants"
    ui.options = nil
    ui:navigate("options")
    assert(not ui.activeView.guidamiPreference)
    ui:navigate("rewardRecipeMaterials")
    assert(view.legacyGuide:IsShown() and not farm.frame:IsShown())
    print(
        "PASS Guidami preference: default, stop with guide closed, saved OFF, explicit start after ON, normal mode"
    )
    return
end

if arg[2] == "guidami-vendor" then
    local map, bind, hasPosition = 1454, "Picco del Tuono", true
    local playerX, playerY = 0.63, 0.46
    api.C_Map.GetBestMapForUnit = function()
        return map
    end
    api.C_Map.GetPlayerMapPosition = function(id)
        assert(id == map)
        if hasPosition then
            return {
                GetXY = function()
                    return playerX, playerY
                end,
            }
        end
    end
    api.C_Map.GetMapWorldSize = function(id)
        assert(id == map)
        return 3000, 1000
    end
    api.GetBindLocation = function()
        return bind
    end
    api.GetMerchantItemInfo, api.BuyMerchantItem, api.InteractUnit = unexpected, unexpected, unexpected
    addon.NameCatalog.zoneName = function(_, id)
        return ({ [1454] = "Orgrimmar", [1456] = "Picco del Tuono" })[id]
    end
    local function expectVendor(name, city, priceText)
        assert(
            farm.action.label.text == ("Compra 80 × Silken Thread da %s · %s"):format(name, city),
            farm.action.label.text
        )
        assert(farm.action.detail.text:find(priceText, 1, true), farm.action.detail.text)
    end

    wardrobe[0][1].stackCount, wardrobe[0][2] = 280, nil
    core.private:dirty("bags")
    tick()
    expectVendor("Tamar", "Orgrimmar", "450 rame per pezzo")
    assert(view.farmDiagnostic.vendor.x == 0.630 and view.farmDiagnostic.vendor.y == 0.452)
    core.build = { project = addon.project, build = "71542" }
    local mapFrame, container, canvas = frame(), frame(), frame()
    local canvasLeft, shownMap = 0, 1454
    local function noop() end
    mapFrame.GetMapID = function()
        return shownMap
    end
    mapFrame.GetCanvasContainer = function()
        return container
    end
    mapFrame.GetCanvas = function()
        return canvas
    end
    mapFrame.GetFrameLevel = function()
        return 20
    end
    mapFrame.OnMapChanged, mapFrame.OnCanvasPanChanged = noop, noop
    mapFrame.OnCanvasScaleChanged, mapFrame.OnCanvasSizeChanged = noop, noop
    UIParent.GetEffectiveScale = function()
        return 1
    end
    canvas.GetEffectiveScale, container.GetEffectiveScale =
        UIParent.GetEffectiveScale, UIParent.GetEffectiveScale
    canvas.GetRect = function()
        return canvasLeft, 0, 500, 500
    end
    container.GetRect = function()
        return 0, 0, 500, 500
    end
    api.WorldMapFrame = mapFrame
    api.EventRegistry = { RegisterCallback = function() end }
    api.hooksecurefunc = function(target, method, callback)
        target[method] = callback
    end
    ui:refreshGuidamiWorldMap(view)
    local destination = assert(ui.guidamiWorldMap)
    local point = assert(destination.vendorPoint)
    assert(destination:IsShown() and destination.title.text:find("63.0, 45.2", 1, true))
    assert(point:IsShown() and point.offsetX == 315 and math.abs(point.offsetY - 274) < 0.001)

    if arg[3] == "zone-change" then
        local eventFrame = frame()
        local makeFrame, platformNew = CreateFrame, addon.Platform.new
        CreateFrame = function()
            return eventFrame
        end
        addon.Platform.new = function()
            return core.platform
        end
        assert(loadfile(source .. "/Main.lua"))("Viperium", addon)
        CreateFrame, addon.Platform.new = makeFrame, platformNew

        local function upvalue(fn, key, replacement)
            for i = 1, math.huge do
                local name, value = debug.getupvalue(fn, i)
                assert(name, key)
                if name == key then
                    if replacement then
                        debug.setupvalue(fn, i, replacement)
                    end
                    return value
                end
            end
        end
        local dispatch = assert(eventFrame.scripts.OnEvent)
        upvalue(dispatch, "core", core)
        local handlers = upvalue(dispatch, "handlers")
        local zoneChanged = upvalue(handlers.ZONE_CHANGED_NEW_AREA, "zoneContextChanged")
        upvalue(upvalue(zoneChanged, "craftingContextChanged"), "ui", ui)
        core.activities.invalidate = noop
        -- 3.0 also maintains battleground competitions on zone change; that is
        -- covered by tests/battleground_honor.lua and is inert here.
        addon.BattlegroundHonor = { maintain = noop }
        core.platform.serverTime = core.platform.serverTime or function()
            return 0
        end
        core.release = {
            current = { text = "test" },
            mode = "D",
            canInspect = function()
                return false
            end,
        }
        ui:toggle()
        assert(not ui.frame:IsShown() and view.farmingEnabled)

        local function changeZone()
            local before = updates
            dispatch(eventFrame, "ZONE_CHANGED_NEW_AREA")
            assert(core.guidamiInputsChanged)
            local changed = core.guidamiInputsChanged
            core.guidamiInputsChanged = nil
            ui:refresh(changed)
            ui:refresh()
            assert(updates == before + 1 and ui.activeView == view and not ui.frame:IsShown())
            assert(view.farmingEnabled and view.guidamiStarted and view.selectedSkill == 165)
        end

        map, shownMap = 1456, 1456
        changeZone()
        expectVendor("Shadi Mistrunner", "Picco del Tuono", addon.L.farmVendorPriceUnknown)
        assert(point:IsShown() and math.abs(point.offsetX - 203) < 0.001)

        local readPlayerPosition = api.C_Map.GetPlayerMapPosition
        api.C_Map.GetMapWorldSize = function()
            return 3000, 1000
        end
        api.C_Map.GetPlayerMapPosition = function(id)
            assert(id == 1454)
            return {
                GetXY = function()
                    map = 1456 -- the client switches map while delivering the previous position
                    return 0.48, 0.80
                end,
            }
        end
        map, shownMap = 1454, 1454
        changeZone()
        expectVendor("Shadi Mistrunner", "Picco del Tuono", addon.L.farmVendorPriceUnknown)
        assert(not view.farmDiagnostic.vendor.x and not destination:IsShown() and not point:IsShown())

        api.C_Map.GetPlayerMapPosition = readPlayerPosition
        shownMap = 1456
        changeZone()
        assert(destination:IsShown() and point:IsShown())
        print(
            "PASS Guidami vendor: dispatcher changes capital once, rejects stale position, preserves closed session"
        )
        return
    end

    playerX, playerY = 0.48, 0.80
    view:refresh(true)
    expectVendor("Shimra", "Orgrimmar", "Prezzo non noto.")
    assert(not view.farmDiagnostic.vendor.price)
    assert(
        destination.vendorPoint == point
            and point:IsShown()
            and point.offsetX == 240
            and math.abs(point.offsetY - 99) < 0.001
            and destination.title.text:find("48.0, 80.2", 1, true)
    )
    canvasLeft = -500
    mapFrame:OnCanvasPanChanged()
    assert(not point:IsShown())
    canvasLeft = 0
    mapFrame:OnCanvasPanChanged()
    assert(point:IsShown())

    hasPosition = false
    view:refresh(true)
    expectVendor("Tamar", "Orgrimmar", "450 rame per pezzo")
    map = 1412
    view:refresh(true)
    expectVendor("Shadi Mistrunner", "Picco del Tuono", addon.L.farmVendorPriceUnknown)
    assert(not destination:IsShown())
    shownMap = 1456
    mapFrame:OnMapChanged()
    assert(destination:IsShown() and point:IsShown())
    bind, shownMap = nil, 1454
    view:refresh(true)
    expectVendor("Tamar", "Orgrimmar", "450 rame per pezzo")

    wardrobe[0][2] = { itemID = 4291, stackCount = 80 }
    core.private:dirty("bags")
    tick()
    assert(farm.action.label.text == "Crea 20 × Nightscape Pants" and not view.farmDiagnostic.vendor)
    assert(not destination:IsShown() and not point:IsShown() and activeCalls == 0)
    print(
        "PASS Guidami vendor: Tamar/Shimra from observed points, price guard, fallback, map clipping and craft"
    )
    return
end

if arg[2] == "guidami-supply-stop" then
    -- Synthetic quantities exercise two contiguous, observed catalog bands.
    -- The gathering source, capture guards, inventory and UI are real paths.
    local model = addon.RewardRecipeMaterials
    local original = model.leatherworkingRoute
    local first = { id = 2165, name = "Medium Armor Kit" }
    local second = { id = 7135, name = "Dark Leather Pants" }
    local function reagents(leather)
        return { { 2321, 2 }, { 2319, leather }, { 2320, 1 } }
    end
    model.leatherworkingRoute = function(value, faction)
        if value.rank ~= 100 and value.rank ~= 101 then
            return original(value, faction)
        end
        local atStart = value.rank == 100
        return {
            recipe = atStart and first or second,
            firstYellow = value.rank + 1,
            target = value.rank + 1,
            materials = reagents(atStart and 8 or 6),
        }
    end
    model.guidamiMerchantSource = function(_, id)
        if id == 2320 or id == 2321 then
            return { name = "Mercante di prova", city = "Orgrimmar", map = 1454 }
        end
    end
    local function recipe(info, amount)
        local materials = {}
        for _, row in ipairs(reagents(amount)) do
            materials[#materials + 1] = { quantity = row[2], options = { { id = row[1] } } }
        end
        return {
            id = info.id,
            difficulty = "optimal",
            skillUpConfirmed = true,
            gates = "clear",
            materials = materials,
        }
    end
    skill.rank = 100
    local capture = { rank = 100, maximum = 225, recipes = { recipe(first, 8), recipe(second, 6) } }
    core.activities.professionRecipes[165] = capture
    api.C_Container.GetContainerNumSlots = function(id)
        return (id == 0 or id == 6) and 3 or 0
    end
    local function stock(leather, coarse, fine)
        wardrobe[0] = {
            leather > 0 and { itemID = 2319, stackCount = leather } or nil,
            coarse > 0 and { itemID = 2320, stackCount = coarse } or nil,
            fine > 0 and { itemID = 2321, stackCount = fine } or nil,
        }
        core.private:dirty("bags")
        tick()
    end
    local function expect(text)
        assert(farm.action.label.text:find(text, 1, true), text .. " / " .. farm.action.label.text)
    end
    stock(3, 2, 4)
    expect("Raccogli 11 × Medium Leather")
    assert(farm.zoneRemaining == 11)
    farm.routeToggle:Click()
    expect("Raccogli 11 × Medium Leather")
    stock(5, 2, 4)
    expect("Raccogli 9 × Medium Leather")
    stock(8, 2, 4)
    expect("Raccogli 6 × Medium Leather")
    stock(14, 2, 4)
    expect("Crea 1 × Medium Armor Kit")
    assert(not farm.supplyStop)

    capture.recipes[2] = nil
    stock(3, 2, 4)
    expect("Raccogli 5 × Medium Leather")
    capture.recipes[2] = recipe(second, 6)

    stock(14, 0, 0)
    expect("Compra da Mercante di prova")
    local function sortedAmounts(firstAmount, secondAmount)
        local text = farm.action.detail.text
        local a = text:find(firstAmount, 1, true)
        local b = text:find(secondAmount, 1, true)
        assert(a and b and a < b, text)
    end
    sortedAmounts("2 × Coarse Thread", "4 × Fine Thread")
    stock(14, 1, 0)
    sortedAmounts("1 × Coarse Thread", "4 × Fine Thread")
    stock(14, 2, 4)
    expect("Crea 1 × Medium Armor Kit")

    wardrobe[6] = { { itemID = 2321, stackCount = 1 }, { itemID = 2320, stackCount = 1 } }
    openBank()
    core.private:dirty("bank")
    stock(14, 0, 0)
    expect("Ritira dalla banca")
    sortedAmounts("1 × Coarse Thread", "1 × Fine Thread")
    wardrobe[6] = {}
    core.private:dirty("bank")
    stock(14, 1, 1)
    expect("Compra da Mercante di prova")
    sortedAmounts("1 × Coarse Thread", "3 × Fine Thread")
    stock(14, 2, 4)
    expect("Crea 1 × Medium Armor Kit")
    print(
        "PASS Guidami supply stop: 11 → 9 → 6 → craft, verified future, sorted vendor and bank, no double count"
    )
    return
end

if arg[2] == "guidami-current-batch" then
    local kit = {
        id = 10487,
        item = 8173,
        difficulty = "medium",
        skillUpConfirmed = true,
        gates = "clear",
        materials = {
            { quantity = 5, options = { { id = 4304 } } },
            { quantity = 1, options = { { id = 4291 } } },
        },
    }
    api.C_Container.GetContainerNumSlots = function(id)
        return (id == 0 or id == 6) and 2 or 0
    end
    api.C_Map.GetBestMapForUnit = function() end
    local function stage(rank, recipe)
        skill.rank = rank
        core.activities.professionRecipes[165] = { rank = rank, maximum = 225, recipes = { recipe } }
    end
    local function stock(leather, thread)
        wardrobe[0] = {
            leather > 0 and { itemID = 4304, stackCount = leather } or nil,
            thread > 0 and { itemID = 4291, stackCount = thread } or nil,
        }
        core.private:dirty("bags")
        tick()
        ui:refresh(true)
    end
    local function expect(text)
        assert(farm.action.label.text:find(text, 1, true), farm.action.label.text)
        local card = assert(ui.guidamiObjective)
        assert(card:IsShown() and card.title.text:find(text, 1, true), card.title.text)
        return card
    end

    core.release = {
        current = { text = "test" },
        mode = "D",
        canInspect = function()
            return false
        end,
    }
    stage(195, kit)
    ui:toggle()
    assert(not ui.frame:IsShown() and view.farmingEnabled)
    stock(75, 0)
    expect("Compra 15 × Silken Thread")
    stock(75, 1)
    expect("Compra 14 × Silken Thread")
    stock(60, 1)
    wardrobe[6] = { { itemID = 4304, stackCount = 15 }, { itemID = 4291, stackCount = 5 } }
    openBank()
    tick()
    ui:refresh(true)
    local card = expect("Ritira dalla banca")
    for _, material in ipairs({ "15 × Thick Leather", "5 × Silken Thread" }) do
        assert(farm.action.detail.text:find(material, 1, true), farm.action.detail.text)
        assert(card.progress.text:find(material, 1, true), card.progress.text)
    end
    wardrobe[6] = {}
    core.private:dirty("bank")
    stock(75, 6)
    expect("Compra 9 × Silken Thread")
    stock(75, 15)
    expect("Crea 15 × Thick Armor Kit (stima)")

    stage(200, kit)
    stock(25, 1)
    expect("Compra 4 × Silken Thread")
    assert(farm.action.detail.text:find("Circa 5", 1, true))
    stock(25, 5)
    expect("Crea 5 × Thick Armor Kit (numero indicativo)")

    stage(205, pants)
    stock(280, 79)
    expect("Compra 1 × Silken Thread")
    stock(280, 80)
    expect("Crea 20 × Nightscape Pants")
    print(
        "PASS Guidami current batches: full-range estimate, indicative budget, bank grouping and exact recipe"
    )
    return
end

if arg[2] == "reserve" then
    local function expect(text, diagnostic)
        assert(farm.action.label.text:find(text, 1, true), farm.action.label.text)
        local line = addon.RewardRecipeMaterialsView.farmingDiagnostic(core, profile, view)
        assert(line:find(diagnostic, 1, true), line)
    end
    expect("Raccogli 180 × Thick Leather", "action=gather reason=needs_materials")
    openBank()
    tick()
    expect("Ritira 50 × Thick Leather", "action=withdraw reason=observed_bank")
    bankOpen = false
    core.private:bank(false)
    core.private:dirty("bags")
    tick()
    expect("Controlla Banca personale", "action=verify_reserve reason=bank_saved item=4304 left=180")
    assert(farm.action.label.text:find("Ultima scorta letta: 50.", 1, true))

    openBank()
    tick()
    wardrobe[0][1].stackCount, wardrobe[6][1] = 150, nil
    core.private:dirty("bags")
    core.private:dirty("bank")
    bankOpen = false
    core.private:bank(false)
    tick()
    expect("Controlla Banca personale", "action=verify_reserve reason=bank_unverified item=4304 left=130")
    assert(
        inventory().bags.containers[0].slots[1].count == 150
            and inventory().bank.containers[6].slots[1].count == 50
    )
    local replans = updates
    for _ = 1, 10 do
        ui:refresh()
    end
    assert(updates == replans)
    expect("Controlla Banca personale", "action=verify_reserve reason=bank_unverified")
    openBank()
    wardrobe[6][1] = { itemID = 4304, stackCount = 130 }
    tick()
    expect("Ritira 130 × Thick Leather", "action=withdraw reason=observed_bank")
    wardrobe[0][1].stackCount, wardrobe[6][1] = 280, nil
    core.private:dirty("bank")
    core.private:dirty("bags")
    bankOpen = false
    core.private:bank(false)
    tick()
    expect("Crea 20 × Nightscape Pants", "action=craft reason=exact")
    assert(core.private:record().farmPending.bank and inventory().bank.containers[6].slots[1].count == 130)

    openBank()
    tick()
    bankOpen = false
    core.private:bank(false)
    wardrobe[0][1].stackCount = 150
    mailCount, totalMail = 130, 1
    api.GetInboxItem = function()
        return "Thick Leather", 4304, 0, mailCount
    end
    inbox("MAIL_SHOW")
    inbox("MAIL_INBOX_UPDATE")
    core.private:dirty("bags")
    tick()
    expect("Ritira 130 × Thick Leather", "action=withdraw reason=observed_mailbox")
    core.private:mailbox("MAIL_PICKUP_ATTEMPT")
    wardrobe[0][1].stackCount, mailCount, totalMail = 280, 0, 0
    inbox("MAIL_CLOSED")
    core.private:dirty("bags")
    tick()
    expect("Crea 20 × Nightscape Pants", "action=craft reason=exact")
    assert(core.private:record().farmPending.mailbox and inventory().mailbox.slots[4].count == 130)

    wardrobe[0][1].stackCount = 150
    core.private:dirty("bags")
    tick()
    expect("Controlla Posta", "action=verify_reserve reason=mailbox_unverified item=4304 left=130")
    replans = updates
    for _ = 1, 10 do
        ui:refresh()
    end
    assert(updates == replans)
    inbox("MAIL_SHOW")
    inbox("MAIL_INBOX_UPDATE")
    tick()
    inbox("MAIL_CLOSED")
    expect("Raccogli 130 × Thick Leather", "action=gather reason=needs_materials")
    assert(activeCalls == 0)
    print(
        "PASS FARM-RESERVE: saved/partial/empty, bank and mail close before debounce, UI/diagnostic parity, no repeat recalculation"
    )
    return
end

if arg[2] == "diagnostics" then
    -- Use the installed Diagnostics button callback without running the
    -- unrelated matrix or constructing the full overview in the harness.
    local file = assert(io.open(source .. "/UI.lua", "r"))
    local uiCode = file:read("*a")
    file:close()
    local body = assert(
        uiCode:match(
            "local equipCheck = Theme%.button%(frame, L%.diagnosticsCollect, 180, 36, function%(%)\n(.-)\n    end%)\n    equipCheck:SetPoint"
        )
    )
    local export = assert(load("return function(self, addon, L)\n" .. body .. "\nend"))()
    local report, exports
    exports = 0
    addon.LiveChecks = { appendLocalSummary = function() end }
    addon.DebugLog = {
        showReport = function(value)
            report, exports = value, exports + 1
        end,
    }
    addon.RewardEquipmentView = { appendEquipmentChecks = function() end }
    addon.ProfileReader = {
        dualSpecDiagnostic = function()
            return "test"
        end,
    }
    addon.UpgradeSuggestions = { appendPilotDiagnostic = function() end }
    local diagnostics = { page = "diagnostics", core = core, rewardRecipeMaterials = view }
    -- Close the widget as navigation does. The snapshot describes the last
    -- observed map state for the current plan, not an open diagnostic map.
    view:closeFarmingMap()
    inventory().mailbox.slots[1] = { sender = "PRIVATE-SENDER", count = 78 }
    inventory().bags.containers[0].slots[1].name = "PRIVATE-INVENTORY"
    export(diagnostics, addon, addon.L)
    local sample = assert(report:match("\n(FARMING | [^\n]+)"))
    assert(
        sample
            == "FARMING | bags=complete bank=complete mail=complete mode=on LW=205/225 SK=220/300 action=gather reason=needs_materials item=4304 left=180 map=open steps=0 replans=4 cache_hits=15",
        sample
    )
    local _, occurrences = report:gsub("\nFARMING |", "")
    assert(occurrences == 1 and not sample:find(main, 1, true))
    assert(not sample:find("PRIVATE", 1, true) and not sample:find("0.25", 1, true))
    assert(updates == 0 and artReads == 2 and activeCalls == 0)
    -- A real bag update changes the missing quantity and advances the step.
    wardrobe[0][1].stackCount = 101
    core.private:dirty("bags")
    tick()
    assert(farm.action.label.text:find("Raccogli 179 × Thick Leather", 1, true))
    assert(updates == 1 and metrics.steps == 1 and metrics.replans == 5)
    artAvailable = false
    farm.mapButtons[1]:Click()
    export(diagnostics, addon, addon.L)
    assert(report:find("left=179 map=fallback steps=1 replans=5", 1, true))
    inventory().bags = { complete = false }
    export(diagnostics, addon, addon.L)
    assert(report:find("bags=partial", 1, true) and report:find("action=unverified", 1, true))
    farm.toggle:Click()
    export(diagnostics, addon, addon.L)
    assert(report:find("mode=off", 1, true) and report:find("action=none reason=consultation", 1, true))
    assert(report:find("map=closed", 1, true) and exports == 4)
    addon.releaseBlocked = true
    export(diagnostics, addon, addon.L)
    addon.releaseBlocked = false
    addon.debugBuild = false
    export(diagnostics, addon, addon.L)
    addon.debugBuild = true
    diagnostics.page = "overview"
    export(diagnostics, addon, addon.L)
    assert(exports == 4)
    print(sample)
    print(
        "PASS private Diagnostics export, privacy, stale inputs, debug/release/page guards, and no extra reads"
    )
    return
end

openBank()
tick()
assert(farm.action.label.text:find("Ritira 50 × Thick Leather", 1, true), farm.action.label.text)
assert(core.private:farmWithdrawal(core.private:record()).source == "bank")
assert(zone.caption.text:find("130", 1, true) and zone.frame:IsShown())
wardrobe[0][1].stackCount, wardrobe[6][1] = 150, nil
core.private:dirty("bags")
core.private:dirty("bank")
tick()
assert(farm.action.label.text:find("Raccogli 130 × Thick Leather", 1, true), farm.action.label.text)
assert(zone.caption.text:find("130", 1, true) and zone.frame.topOffset == mapTop and artReads == 2)
-- Per-material source: "Compra tutto ciò che manca" switches the step to the auction house.
assert(farm.buyAll:IsShown() and farm.switchable[1] == 4304, "Thick Leather has no Raccogli/Asta switch")
farm.buyAll:Click()
assert(view.farmSource[4304] == "auction")
assert(farm.action.label.text:find("Cerca 130 × Thick Leather all’asta", 1, true), farm.action.label.text)
view.farmSource[4304] = "gather"
view:refresh(true)
assert(farm.action.label.text:find("Raccogli 130 × Thick Leather", 1, true), farm.action.label.text)
view.farmSource[4304] = nil
local observedRecord = core.private:record()
observedRecord.farmPending.bank = true
ui:refresh()
assert(zone.frame:IsShown() and zone.caption.text:find("non so", 1, true))
assert(zone.frame.topOffset == mapTop and artReads == 2)
observedRecord.farmPending.bank = nil
ui:refresh()
assert(zone.caption.text:find("130", 1, true))
bankOpen = false
core.private:bank(false)
profile.professions = { values = { skill } }
ui:refresh()
assert(farm.action.label.text:find("Cerca 130 × Thick Leather all’asta", 1, true))
assert(not zone.frame:IsShown() and not farm.mapButtons[1]:IsShown())
wardrobe[0][1].stackCount = 280
core.private:dirty("bags")
tick()
assert(farm.action.label.text == "Crea 20 × Nightscape Pants" and farm.action.itemID == 8193)

-- Reopen on a shortage, then disable farming before changing recipe.
profile.professions = { values = { skill, skinning } }
wardrobe[0][1].stackCount = 200
core.private:dirty("bags")
tick()
assert(not zone.frame:IsShown() and artReads == 2)
farm.mapButtons[1]:Click()
assert(zone.frame:IsShown())
farm.toggle:Click()
assert(farm.action:IsShown() and farm.toggle.text == "Guidami")
assert(not zone.frame:IsShown() and not zone.frame.scripts.OnUpdate)
farm.toggle:Click()
assert(not zone.frame:IsShown() and artReads == 3)
farm.mapButtons[1]:Click()
assert(zone.frame:IsShown())

skill = { id = 165, name = "Conciatura", rank = 20, maximum = 75 }
profile.professions = { values = { skill } }
wardrobe[0] = { { itemID = 2934, stackCount = 3 } }
local scraps = {
    id = 2881,
    difficulty = "medium",
    skillUpConfirmed = true,
    gates = "clear",
    materials = { { quantity = 3, options = { { id = 2934 } } } },
}
core.activities.professionRecipes[165] = { rank = 20, maximum = 75, recipes = { scraps } }
core.private:dirty("bags")
tick()
assert(not zone.frame:IsShown() and not farm.mapButtons[1]:IsShown())
assert(not farm.routeRows[1].label.text:find("20–30", 1, true))
assert(farm.action.label.text:find("Crea 1 × Light Leather", 1, true) and farm.action.itemID == 2318)
wardrobe[0] = {}
core.private:dirty("bags")
tick()
assert(farm.action.label.text:find("Cerca 3 × Ruined Leather Scraps", 1, true))
inventory().bags = { complete = false }
ui:refresh()
assert(farm.action.label.text == addon.L.farmAwaitStock)
assert(activeCalls == 0, "no automatic game operations, coordinates, or live stock query")
assert(
    api.C_Map.GetUserWaypoint() == waypoint
        and waypoint.map == 1454
        and waypoint.x == 0.25
        and waypoint.y == 0.60
        and tracking.quest == 123
)
local delayed = addon.FarmZoneMap.new(frame(), core.platform, function() end)
delayed:open(addon.FarmLeatherworkingSlice.gatheringZones(10548, 4304, skinning, 44)[1], "Feralas")
delayed.frame.scripts.OnUpdate(delayed.frame, 2)
assert(not delayed.artReady and not delayed.frame.scripts.OnUpdate)
assert(delayed.note.text:find("Mappa non disponibile", 1, true))
delayed:close()
print("PASS FARM-03B explicit zone map, delayed art, transfer counter, OFF and stage change")

local firstAid = { id = 129, name = "Primo Soccorso", rank = 1, maximum = 75 }
local cooking = { id = 185, name = "Cucina", rank = 50, maximum = 75 }
local fishing = { id = 356, name = "Pesca", rank = 50, maximum = 75 }
skill = { id = 165, name = "Conciatura", rank = 185, maximum = 225 }
profile.professions = { values = { skill, skinning, firstAid, cooking, fishing } }
view.back:Click()
local choices = {}
for i, tab in ipairs(view.tabs) do
    choices[tab.skillID or false] = i
end
assert(#view.skills == 3 and choices[165] and choices[129] and choices.combined and not choices[393])
api.GetItemCount = function()
    return 0
end
local aidCapture = {
    rank = 1,
    maximum = 75,
    recipes = {
        {
            id = 3275,
            name = "Linen Bandage",
            difficulty = "optimal",
            skillUpConfirmed = true,
            gates = "clear",
            materials = { { quantity = 1, options = { { id = 2589 } } } },
        },
    },
}
core.activities.professionRecipes[129] = aidCapture
local savedBank, savedMail = inventory().bank, inventory().mailbox
inventory().bank, inventory().mailbox = nil, nil
local function checkNextStep(professions, id, expected)
    profile.professions = { values = professions }
    ui:refresh()
    assert(view.tabs[1].skillID == id)
    view.tabs[1]:Click()
    assert(view.legacyGuide:IsShown() and not farm.frame:IsShown())
    assert(view.step:IsShown() and view.stepCaption.text == addon.L.rewardProfessionNextStep, tostring(id))
    assert(view.body.text:find(expected, 1, true), view.body.text)
    if view.recipeRow:IsShown() then
        assert(view.step.topOffset > view.recipeRow.topOffset)
    end
    view.back:Click()
end
checkNextStep({ skinning }, 393, "Cerca")
checkNextStep({ firstAid }, 129, "Linen Bandage")
assert(core.activities.professionRecipes[129] == aidCapture)
checkNextStep({ firstAid }, 129, "Linen Bandage")
checkNextStep({ cooking }, 185, "Smoked Bear Meat")
checkNextStep({ fishing }, 356, "Pesca")
checkNextStep({ cooking, fishing }, "combined", "ricetta")
assert(not inventory().bank and not inventory().mailbox)
inventory().bank, inventory().mailbox = savedBank, savedMail
print("PASS Professioni: action first in Skinning, First Aid, Cooking, Fishing and the combined guide")
api.GetItemCount = unexpected

owner = alt
skill = { id = 165, name = "Conciatura", rank = 205, maximum = 225 }
profile.professions = { values = { skill, skinning } }
view = enter()
assert(view.tabs[1]:IsShown() and not view.farmingPanel)
print(
    "PASS FARM-03A chooser, consultation, single actions, cohort transfers, cache refresh and other professions"
)

owner = main
skill = { id = 165, name = "Conciatura", rank = 1, maximum = 75 }
profile.professions = { values = { skill } }
view = enter()
tick()
local function prepared(rank, cap)
    skill = { id = 165, name = "Conciatura", rank = rank, maximum = cap }
    profile.professions = { values = { skill } }
    local band = coverage(skill, "Horde", 44).bands[1]
    local snapshot = { complete = true, observedAt = now, containers = { [0] = { slots = {} } } }
    local capture = { rank = rank, maximum = cap, recipes = {} }
    if rank < cap then
        local materials = {}
        for i, row in ipairs(band.materials) do
            materials[i] = { quantity = row.total / band.craftCount, options = { { id = row.id } } }
            snapshot.containers[0].slots[i] =
                { id = row.id, count = band.state == "conditional" and row.total * 15 or row.total }
        end
        capture.recipes[1] = {
            id = band.recipe.id,
            materials = materials,
            gates = "clear",
            skillUpConfirmed = true,
            difficulty = band.state == "exact" and "optimal" or "medium",
        }
    end
    inventory().bags = snapshot
    core.activities.professionRecipes[165] = capture
    return capture
end

prepared(1, 75)
view.tabs[1]:Click()
farm = assert(view.farmingPanel)
assert(farm.action:IsShown() and farm.action.label.text:find("Crea", 1, true))
farm.toggle:Click()
local start = os.clock()
local totalUpdates = updates
for rank = 1, 300 do
    local cap = rank <= 75 and 75 or rank <= 150 and 150 or rank <= 225 and 225 or 300
    local capture = prepared(rank, cap)
    ui:refresh()
    assert(view.selectedSkill == 165 and farm.frame:IsShown() and not view.legacyGuide:IsShown(), rank)
    if rank == 300 then
        assert(not farm.action:IsShown() and farm.complete.text:find("300/300", 1, true), rank)
    elseif rank == cap then
        local trainer = ({ [75] = "Karolek", [150] = "Una", [225] = "Hahrana Ironhide" })[cap]
        assert(farm.action:IsShown() and farm.action.label.text:find(trainer, 1, true), rank)
    else
        assert(farm.action:IsShown() and farm.action.label.text:find("Crea", 1, true), rank)
    end

    -- Same recipe observation with an incomplete bag read must not create a zero.
    local complete = inventory().bags
    inventory().bags = { complete = false }
    ui:refresh()
    if rank < cap then
        assert(farm.action.label.text == addon.L.farmAwaitStock, rank)
    end

    -- A fresh bag read without a readable recipe is still insufficient.
    inventory().bags = complete
    core.activities.professionRecipes[165] = { rank = rank, maximum = cap, recipes = {} }
    ui:refresh()
    if rank < cap then
        -- The read lacks the route recipe: learn it (from the trainer), no farming.
        assert(farm.action.label.text:find("Impara ", 1, true), rank)
        assert(not farm.mapButtons[1]:IsShown(), rank)
    end

    for _ = 1, 5 do
        ui:refresh()
    end
end
assert(updates - totalUpdates == 900, updates - totalUpdates)
assert(activeCalls == 0, "matrix must not call live inventory, map or game actions")
print(
    ("PASS FARM-03C: 300 ranks × 3 inputs, 900 invalidations, 1500 unchanged refreshes, %.3fs simulated"):format(
        os.clock() - start
    )
)

-- Start from a different character with no stored reads and an empty inventory.
owner = "Player-1-CCCC"
core.roster.members[owner] = { level = 1 }
skill = { id = 165, name = "Conciatura", rank = 1, maximum = 75 }
skinning = { id = 393, name = "Scuoiatura", rank = 1, maximum = 75 }
profile.professions = { values = { skill, skinning } }
core.activities.professionOwner = owner
core.activities.professionRecipes[165] = {
    rank = 1,
    maximum = 75,
    recipes = {
        {
            id = 2881,
            item = 2318,
            difficulty = "optimal",
            skillUpConfirmed = true,
            gates = "clear",
            materials = { { quantity = 3, options = { { id = 2934 } } } },
        },
    },
}
wardrobe[0], wardrobe[6] = {}, {}
bankOpen, mailOpen, mailCount, totalMail = false, false, 0, 0
view = enter()
assert(view.tabs[1]:IsShown())
view.tabs[1]:Click()
farm = assert(view.farmingPanel)
farm.toggle:Click()
assert(farm.action.label.text == addon.L.farmAwaitStock)
tick()
assertFarmReads("complete", "first-read", "first-read")
assert(farm.action.label.text:find("Raccogli 105 × Ruined Leather Scraps", 1, true))
assert(not inventory().bank and not inventory().mailbox)
wardrobe[6] = { { itemID = 2934, stackCount = 6 } }
openBank()
tick()
assert(farm.action.label.text:find("Ritira 6 × Ruined Leather Scraps", 1, true))
assert(farm.action.detail.text:find("Totale fino a 30: 105", 1, true))
wardrobe[6], wardrobe[0] = {}, { { itemID = 2934, stackCount = 6 } }
core.private:dirty("bank")
core.private:dirty("bags")
tick()
assert(farm.action.label.text:find("Raccogli 99 × Ruined Leather Scraps", 1, true))
bankOpen = false
core.private:bank(false)
view = enter()
assert(view.tabs[1]:IsShown())
view.tabs[1]:Click()
farm = assert(view.farmingPanel)
farm.toggle:Click()
tick()
assert(farm.action.label.text:find("Raccogli 99 × Ruined Leather Scraps", 1, true), farm.action.label.text)
assertFarmReads("complete", "complete", "first-read")

local getInboxItem = api.GetInboxItem
api.GetInboxItem = function()
    return "Ruined Leather Scraps", 2934, 0, mailCount
end
mailCount, totalMail = 3, 1
inbox("MAIL_SHOW")
inbox("MAIL_INBOX_UPDATE")
tick()
assert(farm.action.label.text:find("Ritira 3 × Ruined Leather Scraps", 1, true), farm.action.label.text)
wardrobe[0][1].stackCount = 9
mailCount, totalMail = 0, 0
inbox("MAIL_INBOX_UPDATE")
tick()
assert(farm.action.label.text:find("Raccogli 96 × Ruined Leather Scraps", 1, true), farm.action.label.text)
inbox("MAIL_CLOSED")
api.GetInboxItem = getInboxItem
assertFarmReads("complete", "complete", "complete")
view.back:Click()
wardrobe[0] = {}
core.private:dirty("bags")
tick()
assert(core.private:farmMissing() == "" and view.tabs[1]:IsShown())

view.tabs[1]:Click()
farm = assert(view.farmingPanel)
local readsBefore = artReads
farm.toggle:Click()
assert(
    farm.action.label.text:find(
        "Raccogli 105 × Ruined Leather Scraps · Valle delle Sfide, Durotar",
        1,
        true
    )
)
assert(
    farm.action.label.text:find("Mottled Boar", 1, true)
        and farm.action.label.text:find("Alternativa: Mulgore · Plainstrider", 1, true)
)
assert(farm.action.detail.text:find("Totale fino a 30: 105 (stima)", 1, true))
assert(
    farm.mapButtons[1]:IsShown()
        and farm.mapButtons[2]:IsShown()
        and not farm.zone
        and artReads == readsBefore
)
local bestMap, locationReads = 9001, 0
local oldBestMap, oldMapInfo = api.C_Map.GetBestMapForUnit, api.C_Map.GetMapInfo
api.Enum.UIMapType = { Zone = 3, Dungeon = 4, Micro = 5 }
api.C_Map.GetBestMapForUnit = function(unit)
    assert(unit == "player")
    locationReads = locationReads + 1
    return bestMap
end
api.C_Map.GetMapInfo = function(id)
    if id == 9001 then
        return { mapType = 5, parentMapID = 1412 }
    end
    if id == 9002 then
        return { mapType = 4, parentMapID = 1412 }
    end
end
local function changedZone()
    core.farmLocalMap = addon.FarmLeatherworkingSlice.readStarterMap(core.platform)
    ui:refresh()
end
changedZone()
assert(
    farm.action.label.text:find("Raccogli 105 × Ruined Leather Scraps · Mulgore · Plainstrider", 1, true)
)
local locationUpdates = updates
ui:refresh()
assert(locationReads == 1 and updates == locationUpdates and artReads == readsBefore)
profile.professions = { values = { skill } }
ui:refresh()
assert(farm.action.label.text:find("Cerca 105 × Ruined Leather Scraps", 1, true))
assert(not farm.mapButtons[1]:IsShown())
profile.professions = { values = { skill, skinning } }
for _, map in ipairs({ 9002, 1444, false }) do
    bestMap = map or nil
    changedZone()
    assert(
        farm.action.label.text:find(
            "Raccogli 105 × Ruined Leather Scraps · Valle delle Sfide, Durotar",
            1,
            true
        )
    )
end
api.C_Map.GetBestMapForUnit, api.C_Map.GetMapInfo = oldBestMap, oldMapInfo
print(
    "PASS FARM-MAP-LOCAL: local parent, unknown or ineligible map, Skinning eligibility and unchanged refresh"
)

farm.mapButtons[1]:Click()
assert(farm.zone.frame:IsShown() and artMap == 1411 and farm.zone.caption.text:find("105", 1, true))
farm.mapButtons[2]:Click()
assert(farm.zone.frame:IsShown() and artMap == 1412 and farm.zone.caption.text:find("105", 1, true))
readsBefore = artReads
wardrobe[0] = { { itemID = 2934, stackCount = 100 } }
core.private:dirty("bags")
tick()
assert(
    farm.action.label.text:find("Raccogli 5 × Ruined Leather Scraps", 1, true)
        and farm.action.detail.text:find("Totale fino a 30: 105 (stima)", 1, true)
)
assert(
    farm.zone.frame:IsShown()
        and artMap == 1412
        and farm.zone.caption.text:find("ancora da raccogliere: 5", 1, true)
)
wardrobe[0][1].stackCount = 105
core.private:dirty("bags")
tick()
assert(
    farm.action:IsShown()
        and farm.action.label.text == "Crea 35 × Light Leather (stima)"
        and farm.action.itemID == 2318
)
assert(
    farm.zone.frame:IsShown()
        and artMap == 1412
        and farm.zone.caption.text:find("ancora da raccogliere: 0", 1, true)
)
assert(artReads == readsBefore and farm.mapButtons[1]:IsShown())
farm.mapButtons[2]:Click()
assert(
    not farm.zone.frame:IsShown() and not farm.mapButtons[1]:IsShown() and not farm.mapButtons[2]:IsShown()
)

wardrobe[0] = {}
core.private:dirty("bags")
profile.professions = { values = { skill } }
tick()
assert(farm.action.label.text:find("Cerca 105 × Ruined Leather Scraps all’asta", 1, true))
assert(not farm.mapButtons[1]:IsShown() and not farm.mapButtons[2]:IsShown())
profile.professions = { values = { skill, skinning } }
core.activities.professionRecipes[165] = { rank = 1, maximum = 75, recipes = {} }
ui:refresh()
assert(farm.action.label.text:find("Impara Light Leather", 1, true) and not farm.mapButtons[1]:IsShown())
assert(activeCalls == 0)
print(
    "PASS FARM-03D: new empty character, verified starter alternatives, 105 estimate held, and farm-to-craft"
)

-- Release gate for the historical rank-30 divergence. This uses the actual
-- Light Armor Kit reagent and observed color, unlike the old generic fixture.
skill = { id = 165, name = "Conciatura", rank = 30, maximum = 75 }
profile.professions = { values = { skill } }
core.roster.members[owner].level = 5
local lightKit = {
    id = 2152,
    item = 2304,
    difficulty = "medium",
    skillUpConfirmed = true,
    gates = "clear",
    materials = { { quantity = 1, options = { { id = 2318 } } } },
}
core.activities.professionRecipes[165] = { rank = 30, maximum = 75, recipes = { lightKit } }
wardrobe[0] = { { itemID = 2318, stackCount = 14 } }
core.private:dirty("bags")
view.back:Click()
tick()
view.tabs[1]:Click()
assert(not farm.routeRows[1].label.text:find("30–40", 1, true))
assert(farm.action:IsShown() and farm.action.label.text == "Crea 14 × Light Armor Kit (stima)")
farm.toggle:Click()
assert(farm.action.label.text == "Crea 14 × Light Armor Kit (stima)" and farm.action.itemID == 2304)

inventory().bags = { complete = false }
ui:refresh()
assert(farm.action.label.text == addon.L.farmAwaitStock and not farm.mapButtons[1]:IsShown())
wardrobe[0] = {}
core.private:dirty("bags")
tick()
assert(farm.action.label.text:find("Cerca 14 × Light Leather all’asta", 1, true))
assert(not farm.mapButtons[1]:IsShown())

profile.professions = { values = { skill, skinning } }
ui:refresh()
assert(farm.action.label.text:find("Raccogli 14 × Light Leather · Durotar", 1, true))
assert(farm.action.detail.text:find("Totale fino a 40: 14 (stima)", 1, true))
assert(
    not farm.mapButtons[1]:IsShown(),
    "the generic Light Leather hint does not claim a verified map marker"
)

local lightConversion = {
    id = 2881,
    item = 2318,
    outputMinimum = 1,
    outputMaximum = 1,
    conversionOnly = true,
    materials = { { quantity = 3, options = { { id = 2934 } } } },
}
core.activities.professionRecipes[165] =
    { rank = 30, maximum = 75, recipes = { lightKit, lightConversion = lightConversion } }
wardrobe[0] = { { itemID = 2934, stackCount = 35 }, { itemID = 2318, stackCount = 2 } }
core.private:dirty("bags")
tick()
assert(farm.action.label.text:find("Raccogli 12 × Light Leather", 1, true))
wardrobe[0][1].stackCount = 36
core.private:dirty("bags")
tick()
assert(
    farm.action.label.text:find("Converti 36 × Ruined Leather Scraps in 12 × Light Leather", 1, true),
    farm.action.label.text
)
assert(not farm.mapButtons[1]:IsShown())
ui:refresh()
assert(farm.action.label.text:find("Converti 36 × Ruined Leather Scraps in 12 × Light Leather", 1, true))
wardrobe[0] = { { itemID = 2934, stackCount = 18 }, { itemID = 2318, stackCount = 8 } }
core.private:dirty("bags")
tick()
assert(farm.action.label.text:find("Converti 18 × Ruined Leather Scraps in 6 × Light Leather", 1, true))
wardrobe[0] = { { itemID = 2318, stackCount = 14 } }
core.private:dirty("bags")
tick()
assert(farm.action.label.text == "Crea 14 × Light Armor Kit (stima)")
print(
    "PASS FARM-CURRENT-CONVERSION: actual unit balance, neutral conversion and craft after observed results"
)

-- An observed alternative alone is not evidence that Light Armor Kit can be crafted.
local curedHide = {
    id = 3816,
    difficulty = "medium",
    skillUpConfirmed = true,
    gates = "clear",
    materials = { { quantity = 1, options = { { id = 783 } } }, { quantity = 1, options = { { id = 4289 } } } },
}
core.activities.professionRecipes[165] = { rank = 30, maximum = 75, recipes = { curedHide } }
ui:refresh()
assert(farm.action.label.text:find("Impara Light Armor Kit", 1, true))
assert(farm.action.detail.text:find("Karolek", 1, true))
-- Once learned (persisted recipe list) but absent from the read, the step
-- asks to check it in the window, named as the client names the profession.
local recipesBefore = profile.recipes
profile.recipes = { [165] = { values = { [2152] = { name = "Light Armor Kit" } } } }
skill.name = "Leatherworking"
ui:refresh()
assert(farm.action.label.text == "Controlla Light Armor Kit in Leatherworking", farm.action.label.text)
profile.recipes, skill.name = recipesBefore, "Conciatura"
core.activities.professionRecipes[165] = nil
ui:refresh()
assert(farm.action.label.text == "Apri Conciatura per leggere ricette e colori", farm.action.label.text)
core.activities.professionRecipes[165] = { rank = 30, maximum = 75, recipes = { curedHide } }
ui:refresh()
assert(not farm.mapButtons[1]:IsShown() and activeCalls == 0)
print(
    "PASS FARM-RC rank 30: consultation, 14-kit estimate, unknown stock, auction/gather alternatives, unverified kit"
)

-- FARM-SOURCES replay. Keep all other ingredients covered, so the single
-- action is driven by the verified source under test.
local sourceScenarios = {
    {
        rank = 75,
        cap = 150,
        recipe = 2165,
        name = "Medium Armor Kit",
        difficulty = "optimal",
        map = 1413,
        zone = "Savane",
        skin = 100,
        level = 20,
        npc = "Thunderhawk Hatchling",
        leather = "Medium Leather",
        costs = { { 2319, 4 }, { 2320, 1 } },
        crafts = 15,
    },
    {
        rank = 150,
        cap = 225,
        recipe = 7151,
        name = "Barbaric Shoulders",
        difficulty = "optimal",
        map = 1441,
        zone = "Mille Picchi",
        skin = 135,
        level = 27,
        npc = "Pesterhide Hyena",
        leather = "Heavy Leather",
        costs = { { 4234, 8 }, { 4236, 1 }, { 2321, 2 } },
        crafts = 15,
    },
    {
        rank = 225,
        cap = 300,
        recipe = 19058,
        name = "Rugged Armor Kit",
        difficulty = "medium",
        map = 1449,
        zone = "Cratere di Un’Goro",
        skin = 250,
        level = 50,
        npc = "Ravasaur Runner",
        leather = "Rugged Leather",
        costs = { { 8170, 5 } },
        crafts = 20,
        estimate = " (stima)",
    },
}
api.C_Container.GetContainerNumSlots = function(id)
    return id == 0 and math.max(1, #wardrobe[0]) or id == 6 and 1 or 0
end
artAvailable = false
for _, test in ipairs(sourceScenarios) do
    local material, perCraft = table.unpack(test.costs[1])
    local required = perCraft * test.crafts
    local recipe = {
        id = test.recipe,
        difficulty = test.difficulty,
        skillUpConfirmed = true,
        gates = "clear",
        materials = {},
    }
    wardrobe[0] = {}
    for index, row in ipairs(test.costs) do
        recipe.materials[index] = { quantity = row[2], options = { { id = row[1] } } }
        wardrobe[0][index] =
            { itemID = row[1], stackCount = index == 1 and required - 10 or row[2] * test.crafts }
    end
    skill = { id = 165, name = "Conciatura", rank = test.rank, maximum = test.cap }
    profile.professions = { values = { skill } }
    core.roster.members[owner].level = test.level
    core.activities.professionRecipes[165] = { rank = test.rank, maximum = test.cap, recipes = { recipe } }
    core.private:dirty("bags")
    tick()
    assert(farm.action.label.text:find(("Cerca 10 × %s all’asta"):format(test.leather), 1, true))
    assert(not farm.mapButtons[1]:IsShown())

    profile.professions =
        { values = { skill, { id = 393, name = "Scuoiatura", rank = test.skin - 1, maximum = 300 } } }
    ui:refresh()
    assert(not farm.mapButtons[1]:IsShown() and not farm.action.label.text:find("Raccogli", 1, true))

    if test.map == 1413 then
        assert(
            farm.action.label.text == "Alza Skinning fino a 100 · Ornery Plainstrider · Savane",
            farm.action.label.text
        )
        assert(farm.batchSummary.text:find("60 × Medium Leather", 1, true))
        local report = addon.RewardRecipeMaterialsView.farmingDiagnostic(core, profile, view)
        assert(report:find("action=skinning_skillup reason=skinning_rank item=NA left=NA", 1, true))
        local function mediumSkinning(rank, level, cap)
            profile.professions =
                { values = { skill, { id = 393, name = "Scuoiatura", rank = rank, maximum = cap or 150 } } }
            core.roster.members[owner].level = level
            ui:refresh()
            assert(not farm.mapButtons[1]:IsShown())
            return farm.action.label.text
        end
        assert(mediumSkinning(74, 20):find("Cerca 10 × Medium Leather all’asta", 1, true))
        assert(mediumSkinning(75, 20, 75):find("Sblocca Skinning fino a 150 · Thuwd", 1, true))
        for _, rank in ipairs({ 75, 79 }) do
            assert(mediumSkinning(rank, 20) == "Alza Skinning fino a 80 · Ornery Plainstrider · Savane")
            local report = addon.RewardRecipeMaterialsView.farmingDiagnostic(core, profile, view)
            assert(report:find("action=skinning_skillup reason=skinning_rank item=NA left=NA", 1, true))
        end
        for _, rank in ipairs({ 80, 84 }) do
            assert(mediumSkinning(rank, 20) == "Alza Skinning fino a 85 · Zhevra Charger · Savane")
            local report = addon.RewardRecipeMaterialsView.farmingDiagnostic(core, profile, view)
            assert(report:find("action=skinning_skillup reason=skinning_rank item=NA left=NA", 1, true))
        end
        assert(mediumSkinning(80, 19):find("Cerca 10 × Medium Leather all’asta", 1, true))
        assert(mediumSkinning(85, 20) == "Alza Skinning fino a 100 · Ornery Plainstrider · Savane")
    end

    profile.professions =
        { values = { skill, { id = 393, name = "Scuoiatura", rank = test.skin, maximum = 300 } } }
    core.roster.members[owner].level = test.level - 1
    ui:refresh()
    assert(not farm.mapButtons[1]:IsShown() and not farm.action.label.text:find("Raccogli", 1, true))

    core.roster.members[owner].level = test.level
    ui:refresh()
    assert(farm.mapButtons[1]:IsShown() and not farm.zone.frame:IsShown())
    assert(farm.action.label.text:find(("Raccogli 10 × %s · %s"):format(test.leather, test.zone), 1, true))
    if test.map == 1413 then
        assert(not farm.mapButtons[2]:IsShown())
        core.roster.members[owner].level = 24
        profile.professions =
            { values = { skill, { id = 393, name = "Scuoiatura", rank = 120, maximum = 300 } } }
        ui:refresh()
        assert(farm.mapButtons[2]:IsShown() and farm.action.label.text:find("Greater Thunderhawk", 1, true))
    end

    farm.mapButtons[1]:Click()
    assert(artMap == test.map and farm.zone.frame:IsShown())
    assert(
        farm.zone.note.text:find("Mappa non disponibile", 1, true)
            and farm.zone.note.text:find(test.npc, 1, true)
            and farm.zone.note.text:find(test.zone, 1, true)
    )
    assert(farm.zone.caption.text:find("ancora da raccogliere: 10", 1, true))
    local reads = artReads
    wardrobe[0][1].stackCount = required
    core.private:dirty("bags")
    tick()
    assert(farm.action.label.text == ("Crea %d × %s%s"):format(test.crafts, test.name, test.estimate or ""))
    assert(
        farm.zone.frame:IsShown()
            and farm.zone.caption.text:find("ancora da raccogliere: 0", 1, true)
            and artReads == reads
            and artMap == test.map
    )
    farm.mapButtons[1]:Click()
    assert(not farm.zone.frame:IsShown() and not farm.mapButtons[1]:IsShown())
end
assert(activeCalls == 0)
print(
    "PASS FARM-SOURCES: three materials, gated zones, textual fallback, and gathering-to-craft without map reload"
)

-- The profession chooser reaches both read-only projection and the existing
-- Farming action. The projection uses the same captured rank and private bags.
skill = { id = 165, name = "Conciatura", rank = 270, maximum = 300 }
profile.professions = { values = { skill } }
local function projectedRecipe(id, costs)
    local recipe =
        { id = id, difficulty = "optimal", gates = "clear", skillUpConfirmed = true, materials = {} }
    for _, row in ipairs(costs) do
        recipe.materials[#recipe.materials + 1] = { quantity = row[2], options = { { id = row[1] } } }
    end
    return recipe
end
local observedProjection = {
    rank = 270,
    maximum = 300,
    recipes = {
        projectedRecipe(19071, { { 8170, 12 }, { 2325, 1 }, { 14341, 1 } }),
        projectedRecipe(19082, { { 8170, 14 }, { 14047, 10 }, { 14341, 1 } }),
        ruggedConversion = {
            id = 22331,
            item = 8170,
            outputMinimum = 1,
            outputMaximum = 1,
            conversionOnly = true,
            materials = { { quantity = 6, options = { { id = 4304 } } } },
        },
    },
}
core.activities.professionRecipes[165] = observedProjection
wardrobe[0] = {
    { itemID = 8170, stackCount = 190 },
    { itemID = 4304, stackCount = 63 },
    { itemID = 2325, stackCount = 5 },
    { itemID = 14341, stackCount = 15 },
    { itemID = 14047, stackCount = 100 },
}
core.private:dirty("bags")
view.back:Click()
tick()
view.tabs[1]:Click()
farm = assert(view.farmingPanel)
assert(farm.routeToggle:IsShown())
assert(farm.action:IsShown() and farm.routeRows[1]:IsShown())
api.GetSpellTexture = function(id)
    return id + 100000
end
farm.routeToggle:Click()
local projected, unknown = table.unpack(farm.routeRows)
assert(projected:IsShown() and unknown:IsShown())
assert(projected.label.text:find("275–285 · Crea 10 × Runic Leather Headband", 1, true))
assert(projected.itemIcon.texture == 119082)
assert(projected.label.text:find("10 da conversione", 1, true))
assert(unknown.label.text == "285–290 · Runic Leather Headband\nQuantità non nota")
assert(farm.action:IsShown() and not farm.mapButtons[1]:IsShown())

farm.toggle:Click()
local actionBefore = farm.action.label.text
assert(actionBefore == "Crea 5 × Wicked Leather Headband")
local artBefore = artReads
farm.routeToggle:Click()
assert(not unknown:IsShown() and farm.action.label.text == actionBefore)
farm.routeToggle:Click()
assert(projected:IsShown() and farm.action.label.text == actionBefore and artReads == artBefore)
local replansBefore, projectionBefore = updates, projected.label.text
for _ = 1, 15 do
    ui:refresh()
end
assert(updates == replansBefore and projected:IsShown() and projected.label.text == projectionBefore)
assert(farm.action.label.text == actionBefore and artReads == artBefore)

-- Leave the future consultation open while the current lot loses one reagent.
local originalHeight = view.scroll.GetHeight
view.scroll.GetHeight = function()
    return 150
end
view.scroll:SetVerticalScroll(60)
local beforeStockChange = view.farmMetrics.replans
wardrobe[0][1].stackCount = 59
core.private:dirty("bags")
tick()
assert(view.farmMetrics.replans == beforeStockChange + 1)
assert(view.scroll:GetVerticalScroll() == 60 and projected:IsShown())
assert(projected.label.text:find("275–285 · Runic Leather Headband", 1, true))
assert(
    not projected.label.text:find("In attesa", 1, true)
        and not projected.label.text:find("da conversione", 1, true)
)
assert(farm.action.label.text:find("1 × Rugged Leather", 1, true), farm.action.label.text)
assert(not projected.label.text:find("270–275", 1, true))
assert(farm.toggle.text == "Smetti di guidarmi")
ui:refresh()
assert(view.farmMetrics.replans == beforeStockChange + 1 and view.scroll:GetVerticalScroll() == 60)
view.scroll.GetHeight = originalHeight
print("PASS open route: current deficit +1, one replan, same scroll and future consultation")

local readableBags = inventory().bags
inventory().bags = { complete = false }
ui:refresh()
assert(projected:IsShown() and not projected.label.text:find("Crea", 1, true))
assert(farm.action.label.text == addon.L.farmAwaitStock)
inventory().bags = readableBags
core.activities.professionRecipes[165] = nil
ui:refresh()
assert(projected:IsShown() and not projected.label.text:find("Crea", 1, true))
assert(activeCalls == 0)
print(
    "PASS FARM-NEXT-UI: real chooser, native icon, two read-only stages, unknown total, inactive snapshots and unchanged refresh"
)

-- Heavy Leather is short but the character cannot yet use the verified
-- Pesterhide Hyena source. Keep all other reagents available.
skill = { id = 165, name = "Conciatura", rank = 150, maximum = 225 }
local shoulders = projectedRecipe(7151, { { 4234, 8 }, { 4236, 1 }, { 2321, 2 } })
core.activities.professionRecipes[165] = { rank = 150, maximum = 225, recipes = { shoulders } }
wardrobe[0] = {
    { itemID = 4234, stackCount = 110 },
    { itemID = 4236, stackCount = 15 },
    { itemID = 2321, stackCount = 30 },
}
local function skinAt(rank, cap, level)
    profile.professions =
        { values = { skill, { id = 393, name = "Scuoiatura", rank = rank, maximum = cap } } }
    core.roster.members[owner].level = level
end
skinAt(119, 150, 27)
core.private:dirty("bags")
tick()
assert(farm.action.label.text:find("Cerca 10 × Heavy Leather", 1, true))
skinAt(120, 150, 27)
ui:refresh()
assert(farm.action.label.text == "Alza Skinning fino a 135 · Greater Thunderhawk · Savane")
skinAt(134, 150, 27)
ui:refresh()
assert(farm.action.label.text == "Alza Skinning fino a 135 · Greater Thunderhawk · Savane")
assert(farm.action.itemIcon.texture == 134366 and not farm.mapButtons[1]:IsShown())
local skillupReport = addon.RewardRecipeMaterialsView.farmingDiagnostic(core, profile, view)
assert(skillupReport:find("action=skinning_skillup reason=skinning_rank item=NA left=NA", 1, true))
skinAt(134, 150, 26)
ui:refresh()
assert(farm.action.label.text:find("Cerca 10 × Heavy Leather", 1, true))
assert(not farm.mapButtons[1]:IsShown())
skinAt(75, 75, 27)
ui:refresh()
assert(farm.action.label.text:find("Sblocca Skinning fino a 150 · Thuwd · Orgrimmar", 1, true))
assert(farm.action.label.text:find("controlla il livello richiesto", 1, true))
skinAt(135, 150, 27)
ui:refresh()
assert(farm.action.label.text:find("Raccogli 10 × Heavy Leather · Mille Picchi", 1, true))
assert(farm.mapButtons[1]:IsShown())
skinAt(134, 150, 27)
wardrobe[0][3].stackCount = 29
core.private:dirty("bags")
tick()
assert(farm.action.label.text:find("Compra 1 × Fine Thread", 1, true))
wardrobe[0][3].stackCount = 30
wardrobe[6] = { { itemID = 4234, stackCount = 10 } }
openBank()
core.private:dirty("bags")
tick()
assert(farm.action.label.text:find("Ritira 10 × Heavy Leather", 1, true))
wardrobe[0][1].stackCount, wardrobe[6] = 120, {}
core.private:dirty("bags")
core.private:dirty("bank")
tick()
assert(farm.action.label.text == "Crea 15 × Barbaric Shoulders")
assert(not farm.mapButtons[1]:IsShown() and activeCalls == 0)
print(
    "PASS FARM-SKILLUP: documented 120–134 bridge, trainer at cap, level gate, alternatives and bags first"
)

skill = { id = 165, name = "Conciatura", rank = 225, maximum = 300 }
local ruggedKit = projectedRecipe(19058, { { 8170, 5 } })
ruggedKit.difficulty = "medium"
core.activities.professionRecipes[165] = { rank = 225, maximum = 300, recipes = { ruggedKit } }
wardrobe[0], wardrobe[6] = { { itemID = 8170, stackCount = 90 } }, {}
bankOpen = false
core.private:bank(false)
skinAt(219, 300, 50)
core.private:dirty("bags")
tick()
assert(farm.action.label.text:find("Cerca 10 × Rugged Leather", 1, true))
skinAt(220, 300, 50)
ui:refresh()
assert(farm.action.label.text == "Alza Skinning fino a 250 · Feral Scar Yeti · Feralas")
skinAt(249, 300, 50)
ui:refresh()
assert(farm.action.label.text == "Alza Skinning fino a 250 · Feral Scar Yeti · Feralas")
assert(not farm.mapButtons[1]:IsShown())
local ruggedReport = addon.RewardRecipeMaterialsView.farmingDiagnostic(core, profile, view)
assert(ruggedReport:find("action=skinning_skillup reason=skinning_rank item=NA left=NA", 1, true))
skinAt(250, 300, 50)
ui:refresh()
assert(farm.action.label.text:find("Raccogli 10 × Rugged Leather · Cratere di Un’Goro", 1, true))
assert(farm.mapButtons[1]:IsShown())
skinAt(225, 225, 50)
ui:refresh()
assert(farm.action.label.text:find("Sblocca Skinning fino a 300 · Thuwd", 1, true))
skinAt(249, 300, 49)
ui:refresh()
assert(farm.action.label.text:find("Cerca 10 × Rugged Leather", 1, true))
skinAt(249, 300, nil)
ui:refresh()
assert(farm.action.label.text:find("Cerca 10 × Rugged Leather", 1, true))
assert(not farm.mapButtons[1]:IsShown() and activeCalls == 0)
print("PASS FARM-SKILLUP-RUGGED: 219/220, 249/250, cap, player level and no material target while training")

-- Recreate the session-local services while retaining the same SavedVariables.
local previousOwner = owner
local originalSkill = { id = 165, name = "Conciatura", rank = 205, maximum = 225 }
skill = originalSkill
skinAt(220, 300, 44)
profile.recipes = {
    [165] = {
        values = {
            [10548] = {
                name = "Nightscape Pants",
                observedAt = now,
                output = {
                    item = 8193,
                    minimum = 1,
                    maximum = 1,
                    materials = pants.materials,
                    requirementsKnown = true,
                },
            },
        },
    },
}
core.activities.professionOwner = owner
core.activities.professionRecipes[165] = { rank = 205, maximum = 225, recipes = { pants } }
wardrobe[0] = { { itemID = 4304, stackCount = 280 }, { itemID = 4291, stackCount = 80 } }
wardrobe[6] = { { itemID = 4304, stackCount = 25 } }
openBank()
core.private:dirty("bags")
tick()
assert(farm.action.label.text == "Crea 20 × Nightscape Pants")
local savedBank = assert(inventory().bank)
local firstPlan = assert(core.private:record().leatherworkingPlan)
assert(firstPlan.recipe == 10548 and firstPlan.count == 20 and firstPlan.target == 225)
assert(firstPlan.rank == 205 and firstPlan.cap == 225 and firstPlan.version == addon.version)
assert(firstPlan.at == now and firstPlan.reagents[1].total == 280)
assert(not firstPlan.reagents[1].have and not firstPlan.difficulty and not firstPlan.stationMet)
bankOpen = false
core.private:bank(false)
core.activities.professionOwner, core.activities.professionRecipes = nil, {}
view = enter()
tick()
view.tabs[1]:Click()
farm = assert(view.farmingPanel)
assert(inventory().bank == savedBank)
assert(inventory().bank.containers[6].slots[1].count == 25)
assert(inventory().bags.containers[0].slots[1].count == 280)
assert(farm.toggle.text == "Guidami" and farm.lastReading:IsShown())
assert(farm.lastReading.text:find("Ultima lettura", 1, true))
assert(farm.lastReading.text:find("20 da creare", 1, true))
assert(not farm.batchSummary:IsShown() and not farm.mapButtons[1]:IsShown())
assert(farm.action.label.text:find("Apri Conciatura", 1, true))
local version = addon.version
addon.version = "0.0.0"
view:refresh(true)
assert(not farm.lastReading:IsShown())
addon.version = version
view:refresh(true)
assert(farm.lastReading:IsShown())
skill.maximum = 300
skinAt(220, 300, 44)
ui:refresh()
assert(not farm.lastReading:IsShown())

skill = { id = 165, name = "Conciatura", rank = 206, maximum = 225 }
skinAt(220, 300, 44)
ui:refresh()
assert(not view.capture and not farm.batchSummary:IsShown() and not farm.lastReading:IsShown())
assert(farm.action.label.text:find("Apri Conciatura", 1, true))
assert(loadfile(source .. "/Activities.lua"))("Viperium", addon)
setmetatable(core.activities, addon.Activities)
core.activities.core = core
addon.ProfileReader.professions = function()
    return profile.professions
end
core.activities:observeProfession(165, { pants })
ui:refresh()
assert(farm.action.label.text == "Crea 19 × Nightscape Pants", farm.action.label.text)
local nextPlan = core.private:record().leatherworkingPlan
assert(nextPlan ~= firstPlan and nextPlan.count == 19 and nextPlan.rank == 206)
assert(not farm.lastReading:IsShown())

-- Leave a stale live capture attributed to the first owner as an isolation check.
core.activities.professionOwner, core.activities.professionRecipes =
    previousOwner, { [165] = { rank = 205, maximum = 225, recipes = { pants } } }
owner = "Player-1-DDDD"
core.roster.members[owner] = { level = 44 }
profile.recipes = nil
wardrobe[0], wardrobe[6] = {}, {}
view = enter()
tick()
assert(view.tabs[1]:IsShown())
view.tabs[1]:Click()
farm = assert(view.farmingPanel)
assert(not view.capture and not inventory().bank)
assert(next(inventory().bags.containers[0].slots) == nil)
assert(farm.action.label.text:find("Apri Conciatura", 1, true))
assert(not farm.batchSummary:IsShown() and not farm.lastReading:IsShown())
assert(core.private:record().leatherworkingPlan == nil)
print(
    "PASS Leatherworking last reading: saved lot, relog, rank/cap/version guards, fresh replacement and alt isolation"
)
