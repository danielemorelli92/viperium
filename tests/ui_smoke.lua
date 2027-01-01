local addon, World, equal, _, copyTree = ...

local widgets = {}
local function makeWidget()
    local widget = { events = {}, scripts = {}, visible = true }
    local setters = {
        "SetFrameStrata",
        "SetClampedToScreen",
        "SetScale",
        "SetMaxLines",
        "SetMovable",
        "SetResizable",
        "SetResizeBounds",
        "SetBackdrop",
        "SetBackdropColor",
        "SetBackdropBorderColor",
        "SetMaxLetters",
        "SetNumeric",
        "SetAutoFocus",
        "ClearFocus",
        "SetWordWrap",
        "SetFontObject",
        "SetDisabledFontObject",
        "SetFontString",
        "SetTextColor",
        "SetMultiLine",
        "SetScrollChild",
        "SetAlpha",
        "SetFocus",
        "HighlightText",
        "EnableMouse",
        "EnableKeyboard",
        "EnableMouseWheel",
        "RegisterForClicks",
        "RegisterForDrag",
        "SetJustifyH",
        "SetJustifyV",
        "SetSpacing",
        "SetNormalTexture",
        "SetHighlightTexture",
        "SetHitRectInsets",
        "SetTexCoord",
        "SetDrawLayer",
        "SetThickness",
        "SetStartPoint",
        "SetEndPoint",
        "SetVertexColor",
        "GenerateMenu",
        "SetNonSpaceWrap",
        "SetHyperlinksEnabled",
        "SetMotionScriptsWhileDisabled",
    }
    for _, method in ipairs(setters) do
        widget[method] = function() end
    end
    widgets[#widgets + 1] = widget
    widget.SetColorTexture = function(self, ...)
        self.color = { ... }
    end
    widget.SetNormalFontObject = function(self, font)
        self.normalFont = font
    end
    widget.SetChecked = function(self, value)
        self.checked = value
    end
    widget.GetChecked = function(self)
        return self.checked
    end
    widget.SetSize = function(self, width, height)
        self.width, self.height = width, height
    end
    widget.SetWidth = function(self, width)
        self.width = width
    end
    widget.SetHeight = function(self, height)
        self.height = height
    end
    widget.GetParent = function(self)
        return self.parent
    end
    widget.IsMouseOver = function()
        return false
    end
    widget.GetTop = function()
        return 0
    end
    widget.LockHighlight, widget.UnlockHighlight = function() end, function() end
    widget.GetScale = function()
        return 1
    end
    widget.GetWidth = function(self)
        return self.width
    end
    widget.GetHeight = function(self)
        return self.height
    end
    widget.SetParent = function(self, parent)
        self.parent = parent
    end
    -- Like the game client, refuse an anchor to a region that depends on this
    -- one: through its own anchors, or because it is a texture or font string
    -- owned by this frame.
    local function dependsOn(region, target, seen)
        if region == target then
            return true
        end
        if seen[region] then
            return false
        end
        seen[region] = true
        if region.isRegion and region.parent and dependsOn(region.parent, target, seen) then
            return true
        end
        for relative in pairs(region.anchors or {}) do
            if dependsOn(relative, target, seen) then
                return true
            end
        end
        return false
    end
    local function anchor(self, relative)
        if type(relative) ~= "table" then
            relative = self.parent
        end
        if relative == nil then
            return
        end
        if dependsOn(relative, self, {}) then
            error("Action[SetPoint] failed because[Cannot anchor to a region dependent on it]", 3)
        end
        self.anchors = self.anchors or {}
        self.anchors[relative] = true
    end
    widget.ClearAllPoints = function(self)
        self.anchors = nil
    end
    widget.SetAllPoints = function(self, relative)
        anchor(self, relative)
    end
    widget.SetPoint = function(self, ...)
        self.point = { ... }
        anchor(self, (select(2, ...)))
    end
    widget.SetFrameLevel = function(self, level)
        assert(type(level) == "number")
        self.frameLevel = level
    end
    widget.GetFrameLevel = function(self)
        if self.frameLevel ~= nil then
            return self.frameLevel
        end
        return self.parent and self.parent:GetFrameLevel() + 1 or 0
    end
    widget.SetEnabled = function(self, enabled)
        local before = self:IsEnabled()
        self.enabled, self.enabledSet = enabled, true
        local script = self.scripts[enabled and "OnEnable" or "OnDisable"]
        if script and before ~= self:IsEnabled() then
            script(self)
        end
    end
    widget.IsEnabled = function(self)
        return not self.enabledSet or not not self.enabled
    end
    widget.RegisterEvent = function(self, event)
        self.events[event] = true
    end
    widget.UnregisterEvent = function(self, event)
        self.events[event] = nil
    end
    widget.SetScript = function(self, event, fn)
        self.scripts[event] = fn
    end
    widget.GetScript = function(self, event)
        return self.scripts[event]
    end
    widget.HasScript = function(self, event)
        return event ~= "OnClick" or self.kind == "Button" or self.kind == "CheckButton"
    end
    widget.HookScript = function(self, event, fn)
        local before = self.scripts[event]
        self.scripts[event] = function(...)
            if before then
                before(...)
            end
            fn(...)
        end
    end
    widget.GetVerticalScroll = function(self)
        return self.verticalOffset or 0
    end
    widget.SetVerticalScroll = function(self, offset)
        self.verticalOffset = offset
        if self.scripts.OnVerticalScroll then
            self.scripts.OnVerticalScroll(self, offset)
        end
    end
    widget.SetAtlas = function(self, atlas)
        self.atlas = atlas
        return true
    end
    widget.SetupMenu = function(self, generator)
        self.menuGenerator = generator
    end
    widget.SetDefaultText = function(self, value)
        self.defaultText = value
    end
    widget.SetSelectionText = function(self, formatter)
        self.selectionText = formatter
    end
    widget.IsShown = function(self)
        return self.visible
    end
    widget.IsVisible = function(self)
        return not not self.visible and (not self.parent or self.parent:IsVisible())
    end
    widget.SetShown = function(self, visible)
        self.visible = visible
    end
    widget.Show = function(self)
        self.visible = true
    end
    widget.Hide = function(self)
        self.visible = false
    end
    widget.GetStringWidth = function()
        return 60
    end
    widget.GetStringHeight = function()
        return 58
    end
    widget.GetText = function(self)
        return self.text
    end
    widget.SetText = function(self, value)
        assert(type(value) == "string")
        self.text = value
    end
    widget.SetTexture = function(self, asset)
        self.texture = asset
        return true
    end
    widget.CreateTexture = function(self, _, layer)
        local texture = makeWidget()
        texture.parent, texture.layer, texture.isRegion = self, layer, true
        return texture
    end
    widget.CreateLine = widget.CreateTexture
    widget.CreateFontString = function(self)
        local font = makeWidget()
        font.parent, font.isRegion = self, true
        return font
    end
    return widget
end

local world = World.new()
local homeGuild = world.guildName
local player = world:player("Leader", 1)
player.presence = 1
player.classID, player.raceID, player.level = 1, 1, 31
player.equipment = { HeadSlot = { id = 10, link = "|Hitem:10|h[Elmo di prova]|h" } }
player.professionSlots = { [1] = 4, [4] = 9 }
player.professions = {
    [4] = { id = 164, name = "Forgiatura", rank = 10, maximum = 75 },
    [9] = { id = 185, name = "Cucina", rank = 20, maximum = 150 },
}
player.talentGroup = 1
local talents = { nodeIDs = {}, nodes = {} }
player.talentConfigs = { talents }
player.talentSpellNames = { [101] = "Primo talento" }
for index = 1, 11 do
    talents.nodeIDs[index] = index
    talents.nodes[index] = { ID = index, activeRank = 1, activeEntry = { entryID = 100 + index } }
end
for i = 1, 11 do
    local tester = world:player(("Tester%02d Fixture"):format(i), 6)
    tester.presence, tester.lastOnlineYear, tester.lastOnlineHour = 3, 0, i
end
world.players[2].classID, world.players[2].level = 8, 9
world.players[3].classID, world.players[3].level = 2, 60
world.players[6].order = 2 -- Tester05: the first rank after the leader.
world.players[9].presence = 2 -- Tester08: mobile presence sorts after online.
world.players[12].presence = 0 -- Tester11: unknown presence sorts last in either direction.
local cached = world.players[4]
cached.equipment = { HeadSlot = { id = 24, link = "|Hitem:24|h[Elmo dell'alt]|h" } }
cached.professionSlots = { [1] = 7 }
cached.professions = { [7] = { id = 186, name = "Estrazione", rank = 45, maximum = 75 } }
cached.talentGroup = 2
cached.talentConfigs = {
    [2] = {
        nodeIDs = { 24 },
        nodes = { [24] = { ID = 24, activeRank = 3, activeEntry = { entryID = 124 } } },
    },
}
local priorSession = world:connect(cached)
world:step(1)
cached.core = nil
local env = world:api(player)
env.ViperiumDB = priorSession.db
setmetatable(env, { __index = _G })
env._G = env
env.SlashCmdList = {}
env.UIParent = makeWidget()
env.UIParent:SetSize(1920, 1080)
env.Minimap = makeWidget()
env.Minimap.GetWidth = function()
    return 140
end
env.Minimap.GetHeight = env.Minimap.GetWidth
env.Minimap.GetCenter = function()
    return 100, 100
end
env.Minimap.GetEffectiveScale = function()
    return 2
end
env.GetCursorPosition = function()
    return 200, 300
end
env.ViperiumDB["local"].minimapAngle = 0
env.GameTooltip = makeWidget()
env.GameTooltip.SetOwner = function(self, owner)
    self.owner = owner
end
env.GameTooltip.IsOwned = function(self, owner)
    return self.owner == owner
end
env.GameTooltip.SetHyperlink = function(self, link)
    self.link = link
end
env.GameTooltip.AddLine = function(self, line)
    self.line = line
end
env.GameTooltip.Hide = function(self)
    self.visible, self.owner = false, nil
end
local frames, lines, tick = {}, {}
-- The UI that Main creates, for fixtures that drive its real callbacks.
local mainUi
env.CreateFrame = function(kind, _, parent, template)
    local frame = makeWidget()
    frame.kind, frame.parent, frame.template = kind, parent, template
    frames[#frames + 1] = frame
    return frame
end
env.C_Timer = {
    NewTicker = function(_, fn)
        -- The frames up to the next tick are over too.
        tick = function()
            fn()
            local slices = mainUi and mainUi.core.slices
            while slices and slices.jobs[1] do
                slices:pump()
            end
        end
    end,
    After = function() end,
}
env.print = function(line)
    lines[#lines + 1] = line
end

assert(loadfile("tests/database.lua"))()(env)
local game = assert(loadfile("tests/game.lua"))().load({ env = env }, world.guildName, player.name)
local runtime = game.runtime
-- The equipment fixtures were written for the list by slot; the grouping by
-- source has its own check.
runtime.UpgradeView.grouping = "slot"
local root
for _, frame in ipairs(frames) do
    if frame.events.PLAYER_ENTERING_WORLD then
        root = frame
    elseif frame.events.ADDON_LOADED then
        frame.scripts.OnEvent(frame, "ADDON_LOADED", "Viperium")
    end
end
assert(root)
local function fire(event, ...)
    assert(root.events[event])
    root.scripts.OnEvent(root, event, ...)
end
fire("ADDON_LOADED", "Viperium")
mainUi = game.ui
equal(env.SLASH_VIPERIUM1, "/viperium")
equal(env.SLASH_VIPERIUM2, "/vm")
env.ViperiumDB["local"].guildHash = string.rep("a", 64)
player.combat, player.registerCode = true, 2
fire("PLAYER_ENTERING_WORLD")
-- Deaths and counts are heard only while a hunt is open.
assert(root.events.PARTY_KILL and not root.events.UNIT_DIED and not root.events.CRITERIA_UPDATE)
runtime.activeCore.competitions.watchDeaths(true)
fire("PARTY_KILL", "Player-1-1", "Creature-0-1-2-3-77-00000001")
fire("CRITERIA_UPDATE")
fire("UNIT_DIED", "Creature-0-1-2-3-77-00000001")
runtime.activeCore.competitions.watchDeaths(false)
assert(not root.events.UNIT_DIED and not root.events.CRITERIA_UPDATE)
-- The shell checks below read the pages themselves: the login preload (and
-- its loading screen, tests/login_preload.lua) is stopped at once.
runtime.activeCore.preload:finish("test")
local minimap
for _, frame in ipairs(frames) do
    if frame.kind == "Button" and frame.parent == env.Minimap then
        assert(not minimap)
        minimap = frame
    end
end
assert(minimap)
local artwork, background, ring
for _, widget in ipairs(widgets) do
    if widget.parent == minimap then
        if widget.layer == "ARTWORK" then
            artwork = widget
        elseif widget.layer == "BACKGROUND" then
            background = widget
        elseif widget.layer == "OVERLAY" then
            ring = widget
        end
    end
end
assert(artwork and background and ring)
equal(artwork.texture, "Interface\\AddOns\\Viperium\\MinimapIcon.tga")
equal(artwork.point[1], "CENTER")
equal(artwork.point[2], background)
equal(background.point[2], 7)
equal(background.point[3], -5)
equal(ring.texture, 136430)
equal(minimap.point[4], 75)
equal(minimap.point[5], 0)
minimap.scripts.OnDragStart()
assert(minimap.scripts.OnUpdate)
minimap.scripts.OnDragStop()
equal(minimap.scripts.OnUpdate, nil)
equal(minimap.point[5], 75)
equal(env.ViperiumDB["local"].minimapAngle, math.pi / 2)
world.now = world.now + 1
tick()
equal(env.ViperiumDB.schemaVersion, addon.Store.schema)
if runtime.DebugLog then
    env.SlashCmdList.VIPERIUM("log prova")
    assert(runtime.DebugLog.edit:GetText():find("ERROR lua", 1, true))
    assert(env.ViperiumDebugLog and #env.ViperiumDebugLog.entries > 0)
else
    equal(env.SlashCmdList.VIPERIUMLOG, nil)
end
env.SlashCmdList.VIPERIUM("diagnosi")
assert(table.concat(lines, "\n"):find("71139", 1, true))
assert(not table.concat(lines, "\n"):find(world.guildName, 1, true))
assert(table.concat(lines, "\n"):find(runtime.L.status:format(runtime.L.authorized), 1, true))
env.SlashCmdList.VIPERIUM("aiuto")
assert(lines[#lines]:find(runtime.L.help, 1, true))
equal(env.ViperiumDB["local"].guildHash, string.rep("a", 64))
local function shown(widget)
    while widget do
        if widget.visible == false then
            return false
        end
        widget = widget.parent
    end
    return true
end

-- A control of the page comes before an entry of the menu with the same name.
local function activeControl(wanted)
    local entry
    for _, widget in ipairs(widgets) do
        if widget.text == wanted and widget.scripts.OnClick and shown(widget) then
            if not widget.group then
                return widget
            end
            entry = entry or widget
        end
    end
    return entry
end

local admin, action, adminStatus, membersTab
for _, widget in ipairs(widgets) do
    if widget.text == runtime.L.administration then
        admin = widget
    elseif widget.text == runtime.L.liveChecksStart then
        action = widget
    elseif widget.text == runtime.L.adminCheckingRoster then
        adminStatus = widget
    elseif widget.text == runtime.L.members then
        membersTab = widget
    end
end
-- The player is the administrator, the only character that sees this page.
assert(admin and admin.visible and admin.enabled)
assert(action)
if runtime.LiveChecks then
    action.scripts.OnClick(action)
    equal(action:GetText(), runtime.L.liveChecksExport)
    assert(env.ViperiumTestReport)
    equal(env.ViperiumTestReport.network, nil)
    env.C_AuctionHouse = {
        IsThrottledMessageSystemReady = function()
            return true
        end,
        GetBrowseResults = function()
            return {}
        end,
    }
    fire("AUCTION_HOUSE_SHOW")
    tick()
    fire("AUCTION_HOUSE_CLOSED")
    local fishingReads = 0
    env.IsFishingLoot = function()
        fishingReads = fishingReads + 1
        return true
    end
    fire("LOOT_READY", true)
    fire("LOOT_SLOT_CLEARED", 1)
    fire("LOOT_CLOSED")
    fire("CHAT_MSG_LOOT", "Private chat fixture")
    runtime.DebugLog.event("calendar_sync_applied")
    action.scripts.OnClick(action)
    local report = runtime.DebugLog.edit:GetText()
    equal(fishingReads, 1)
    assert(not report:find("loot_ready", 1, true))
    assert(not report:find("fishing_loot_ready", 1, true))
    assert(not report:find("loot_chat", 1, true))
    assert(not report:find("loot_closed", 1, true))
    assert(not report:find("loot_slot_cleared", 1, true))
    assert(not report:find(runtime.L.liveSurfaceLabels.auctionTransport, 1, true))
    assert(report:find("calendar_sync_applied | OSSERVATO x1", 1, true))
    assert(not report:find(runtime.L.liveChecksNetwork, 1, true))
    assert(not report:find(world.guildName, 1, true))
    assert(not report:find("Private chat fixture", 1, true))
    env.SlashCmdList.VIPERIUM("collaudo rete")
    assert(env.ViperiumTestReport.network)
    assert(runtime.DebugLog.edit:GetText():find(runtime.L.liveChecksNetwork, 1, true))
    env.SlashCmdList.VIPERIUM("collaudo nuovo")
    equal(env.ViperiumTestReport.network, nil)
end
-- Members is a tab of the Gilda rail group: available, shown once the group opens.
assert(membersTab and membersTab.available and membersTab.enabled and not shown(membersTab))
assert(activeControl(runtime.L.navigationNames.guild))
local openRosterProfile
-- Navigation tabs sit in the tab strip; the main window is the frame below UIParent.
local membersWindow = membersTab.parent
while membersWindow.parent and membersWindow.parent ~= env.UIParent do
    membersWindow = membersWindow.parent
end
-- The shell opens at 1120×720. The page fixtures below keep the content area
-- they were written for (the 872×520 window of the 2.x shell, 44 units wider
-- and 102 taller with the menu and the one-line bar).
equal(membersWindow:GetWidth(), 1120)
equal(membersWindow:GetHeight(), 720)
mainUi.preferredWidth, mainUi.preferredHeight = 770, 542
membersWindow:SetSize(770, 542)
local savedWidth, savedHeight = membersWindow:GetWidth(), membersWindow:GetHeight()
do
    membersTab.scripts.OnClick(membersTab)
    local online = assert(activeControl(runtime.L.membersOnlineCount:format(1)))
    local directory = online.parent.parent
    local all = assert(activeControl(runtime.L.membersFilter.all))
    local filter = assert(activeControl(runtime.L.membersMoreFilters))
    local needChips = {}
    for key, caption in pairs(runtime.L.membersNeeds) do
        needChips[key] = activeControl(caption)
    end
    local search = nil
    local dropdowns, levelInputs, rows = {}, {}, mainUi.members.table.rows
    local function click(control)
        assert(shown(control) and control.enabled ~= false)
        control.scripts.OnClick(control)
    end
    local function ancestor(widget, target)
        while widget do
            if widget == target then
                return true
            end
            widget = widget.parent
        end
        return false
    end
    local function visibleText(parent, value)
        for _, widget in ipairs(widgets) do
            if widget.text == value and ancestor(widget, parent) and shown(widget) then
                return widget
            end
        end
    end
    for _, widget in ipairs(widgets) do
        if ancestor(widget, directory) then
            if widget.kind == "EditBox" and widget.parent == directory then
                search = widget
            elseif widget.kind == "EditBox" then
                levelInputs[#levelInputs + 1] = widget
            elseif widget.template == "WowStyle1DropdownTemplate" then
                dropdowns[#dropdowns + 1] = widget
            end
        end
    end
    -- Reads a cell of the list; an unused row reads as "".
    local function cellOf(place, key)
        return setmetatable({}, {
            __index = function()
                local control = rows[place]
                return control and shown(control) and control.cells[key].text or ""
            end,
        })
    end
    local cell, levelCell, statusCell = cellOf(1, "name"), cellOf(1, "level"), cellOf(1, "place")
    local secondCell = cellOf(2, "name")
    local row = rows[1]
    assert(online.selected and not all.selected)
    equal(cell.text, player.name)
    equal(secondCell.text, "")
    assert(not shown(dropdowns[1]))
    local function searchFor(value)
        search:SetText(value)
        search.scripts.OnTextChanged(search)
    end
    local function choose(dropdown, label)
        local options = {}
        local function option(_, text, _, callback, value)
            options[text] = function()
                callback(value)
            end
        end
        dropdown.menuGenerator(dropdown, { CreateRadio = option, CreateCheckbox = option })
        assert(options[label])()
    end
    local function typeLevel(field, value)
        field:SetText(value)
        field.scripts.OnTextChanged(field)
    end
    searchFor("Tester01")
    assert(visibleText(directory, runtime.L.membersNoMatches))
    equal(cell.text, "")
    searchFor("")
    click(all)
    assert(all.selected and not online.selected)
    -- Everyone: online first, then by name; one meta line per member.
    equal(cell.text, player.name)
    equal(levelCell.text, tostring(player.level))
    assert(visibleText(directory, "Offline da 1 ora") and visibleText(directory, "Offline da 2 ore"))
    -- "Mi serve": a need narrows the list to the members who can help.
    assert(needChips.tank and needChips.healer and needChips.artisan)
    click(needChips.healer)
    assert(visibleText(directory, runtime.L.membersCanHelpCount:format(0)))
    equal(cell.text, "")
    click(needChips.healer)
    assert(not visibleText(directory, runtime.L.membersCanHelpCount:format(0)))
    click(filter)
    membersWindow:SetSize(724, 542)
    tick()
    assert(shown(dropdowns[1]))
    assert(shown(rows[2]))
    local compactProfession, compactClass = dropdowns[3]:GetWidth(), dropdowns[1]:GetWidth()
    membersWindow:SetSize(1044, 707)
    tick()
    assert(dropdowns[3]:GetWidth() > compactProfession and dropdowns[1]:GetWidth() > compactClass)
    membersWindow:SetSize(savedWidth, savedHeight)
    tick()
    choose(dropdowns[1], runtime.L.membersClassOption:format("Mago"))
    choose(dropdowns[2], runtime.L.membersRankOption:format("New member"))
    searchFor("Tester")
    equal(cell.text, "Tester01 Fixture")
    typeLevel(levelInputs[2], "9")
    typeLevel(levelInputs[1], "10")
    assert(visibleText(directory, runtime.L.membersInvalidLevels))
    typeLevel(levelInputs[1], "9")
    equal(cell.text, "Tester01 Fixture")
    choose(dropdowns[2], runtime.L.membersRankOption:format("Native leader"))
    equal(cell.text, "")
    click(assert(activeControl(runtime.L.membersResetFilters)))
    -- Everyone lists online, then mobile, then offline members.
    equal(cell.text, "Tester08 Fixture")
    equal(secondCell.text, "Tester01 Fixture")
    assert(all.selected)
    searchFor("")
    choose(dropdowns[3], runtime.L.membersProfessionOption:format("Estrazione"))
    equal(cell.text, "Tester03 Fixture")
    click(filter)
    assert(not shown(dropdowns[3]))
    equal(filter.text, runtime.L.membersActiveFilters:format(1))
    equal(cell.text, "Tester03 Fixture")
    click(filter)
    choose(dropdowns[3], runtime.L.membersOnlyArtisans)
    equal(cell.text, "")
    choose(dropdowns[3], runtime.L.membersAllProfessions)
    searchFor("Tester.")
    equal(cell.text, "")
    click(all)
    searchFor(" tEsTeR01-Fixture ")
    equal(cell.text, "Tester01 Fixture")
    equal(levelCell.text, "9")
    click(row)
    local profile = mainUi.members.profileView.pane
    assert(shown(profile))
    -- The path in the bar leads back to the list.
    local function goBack()
        local path = mainUi.members:shellPath()
        equal(path[1].text, runtime.L.members)
        path[1].open()
    end
    local function profileText(text)
        return assert(visibleText(profile, text), text)
    end
    local function profileTab(text)
        -- The navigation also has an "Equipaggiamento" tab: look in the profile only.
        local control
        for _, widget in ipairs(widgets) do
            if
                not control
                and widget.text == text
                and widget.scripts.OnClick
                and shown(widget)
                and ancestor(widget, profile)
            then
                control = widget
            end
        end
        assert(control, text)
        click(control)
        assert(control.selected)
    end
    local function tooltipFor(link)
        for _, widget in ipairs(widgets) do
            if widget.itemLink == link and ancestor(widget, profile) and shown(widget) then
                widget.scripts.OnEnter(widget)
                equal(env.GameTooltip.link, link)
                widget.scripts.OnLeave(widget)
                return
            end
        end
        error(link)
    end
    profileText("Offline da 1 ora")
    assert(activeControl(runtime.L.profileInvite).enabled == false)
    assert(not shown(directory))
    profileTab(runtime.L.profileOpenEquipment)
    profileText(runtime.L.profileWaiting)
    assert(not activeControl(runtime.L.upgradeCompare))
    goBack()
    equal(cell.text, "Tester01 Fixture")
    assert(all.selected)
    searchFor("Tester03")
    equal(levelCell.text, runtime.L.none)
    assert(statusCell.text ~= "")
    click(row)
    profileText("Estrazione")
    profileText("45 su 75")
    profileTab(runtime.L.profileTalents)
    profileText("Talento n. 124")
    profileText("Rango 3")
    profileText(runtime.L.profileTalentGroup:format(2))
    profileTab(runtime.L.profileOpenEquipment)
    profileText(runtime.L.profileSavedEquipment)
    env.QuestIT = {
        Viewer = {
            ItemNameIT = function(name)
                return name == "Elmo dell'alt" and "Elmo tradotto" or nil
            end,
        },
    }
    profileTab(runtime.L.profileTalents)
    profileTab(runtime.L.profileOpenEquipment)
    profileText("Elmo tradotto")
    env.QuestIT = nil
    profileTab(runtime.L.profileTalents)
    profileTab(runtime.L.profileOpenEquipment)
    profileText("Elmo dell'alt")
    profileText(runtime.L.equipmentSlots.HeadSlot)
    tooltipFor("|Hitem:24|h[Elmo dell'alt]|h")
    profileText(
        runtime.L.profileObserved:format(runtime.CalendarWords.shortMoment(1800000000, env.GetServerTime()))
    )
    goBack()
    click(online)
    searchFor("LEADER")
    equal(cell.text, player.name)
    click(row)
    profileText("Guerriero di livello 31 · Umano · ")

    do
        env.GetMoney = function()
            return 23027
        end
        env.UnitLevel = function()
            return player.level
        end
        env.Enum.SpellBookSpellBank, env.Enum.SpellBookItemType = { Player = 0 }, { Spell = 1 }
        env.C_SpellBook = {
            GetNumSpellBookSkillLines = function()
                return 1
            end,
            GetSpellBookSkillLineInfo = function()
                return { itemIndexOffset = 0, numSpellBookItems = 1 }
            end,
            GetSpellBookItemInfo = function()
                return { spellID = 6673, itemType = 1, name = "Urlo di battaglia", subName = "Rango 1" }
            end,
        }
        fire("PLAYER_MONEY")
        fire("SPELLS_CHANGED")
        world.now = world.now + 0.5
        tick()
        profileTab(runtime.L.profileTraining)
        profileText(runtime.L.trainingBalance:format("2 oro, 30 argento, 27 rame"))
        assert(mainUi.members.profileView.listDate.text:find(runtime.L.trainingCatalogueSample, 1, true))
        click(assert(activeControl(runtime.L.trainingKnown)))
        profileText("Urlo di battaglia")
        env.Enum.TrainerType = { General = 0 }
        env.C_Trainer = {
            GetTrainerType = function()
                return 0
            end,
        }
        env.GetNumTrainerServices = function()
            return 1
        end
        env.GetTrainerServiceInfo = function()
            return "Carica", "available", 123, 8, "Rango 1"
        end
        env.GetTrainerServiceCost = function()
            return 95
        end
        fire("TRAINER_SHOW")
        world.now = world.now + 0.5
        tick()
        click(assert(activeControl(runtime.L.trainingBuy)))
        profileText("Carica")
        assert(
            mainUi.members.profileView.listDate.text:find(
                runtime.L.trainingTotal:format("0 oro, 0 argento, 95 rame"),
                1,
                true
            )
        )
        fire("TRAINER_CLOSED")
        env.GetMoney, env.UnitLevel, env.C_SpellBook = nil, nil, nil
        env.C_Trainer, env.GetNumTrainerServices, env.GetTrainerServiceInfo, env.GetTrainerServiceCost =
            nil, nil, nil, nil
        profileTab(runtime.L.profileSummary)
    end

    profileText("Forgiatura")
    profileText("10 su 75")
    profileText("Cucina")
    profileText("20 su 150")
    local settings = {}
    for _, widget in ipairs(widgets) do
        if widget.template == "WowStyle1DropdownTemplate" and ancestor(widget, profile) then
            settings[#settings + 1] = widget
        end
    end
    choose(settings[1], runtime.L.profileCharacterAlt:format(cached.name))
    profileText(runtime.L.profileCharacterAlt:format(cached.name))
    choose(settings[2], runtime.L.combatRoles.TANK)
    choose(settings[2], runtime.L.combatRoles.HEALER)
    profileText(runtime.L.combatRoles.TANK .. ", " .. runtime.L.combatRoles.HEALER)
    -- A second click takes the role off.
    choose(settings[2], runtime.L.combatRoles.TANK)
    profileText(runtime.L.combatRoles.HEALER)
    profileTab(runtime.L.profileRecipes)
    profileText(runtime.L.profileRecipesPending)
    player.recipePane = {
        profession = { professionID = 164, professionName = "Forgiatura" },
        ids = { 101 },
        known = { [101] = { name = "Spada di prova", learned = true } },
        outputs = { [101] = { recipeID = 101, quantityMin = 1, quantityMax = 2, outputItemID = 123 } },
    }
    fire("TRADE_SKILL_SHOW")
    world.now = world.now + 0.5
    tick()
    -- The window is read over the frames after the tick, then shown by the next one.
    world.now = world.now + 0.5
    tick()
    profileText("Spada di prova")
    profileText("Forgiatura · ×1–2")
    tooltipFor("item:123")
    fire("TRADE_SKILL_CLOSE")
    profileTab(runtime.L.profileTalents)
    profileText("Primo talento")
    profileText("Talento n. 111")
    talents.nodes[1].activeRank = 2
    fire("TRAIT_CONFIG_UPDATED", 101)
    world.now = world.now + 0.5
    tick()
    profileTab(runtime.L.profileSummary)
    profileTab(runtime.L.profileTalents)
    equal(profileText("Primo talento").parent.cells.detail.text, "Rango 2")
    profileTab(runtime.L.profileSummary)
    player.professions[9].rank = 21
    fire("SKILL_LINES_CHANGED")
    world.now = world.now + 0.5
    tick()
    profileText("21 su 150")
    profileTab(runtime.L.profileOpenEquipment)
    profileText("Elmo di prova")
    equal(profileText(runtime.L.equipmentSlots.NeckSlot).parent.cells.title.text, runtime.L.profileEmptySlot)
    player.equipment.HeadSlot = { id = 11 }
    fire("PLAYER_EQUIPMENT_CHANGED", 1, true)
    world.now = world.now + 0.5
    tick()
    profileText(runtime.L.profileItemID:format(11))
    player.equipment.HeadSlot.link = "|Hitem:11|h[Elmo sostitutivo]|h"
    fire("GET_ITEM_INFO_RECEIVED", 11, true)
    world.now = world.now + 0.5
    tick()
    profileText("Elmo sostitutivo")
    tooltipFor(player.equipment.HeadSlot.link)
    for _, entry in ipairs(mainUi.members.profileView.table.entries) do
        if entry.detail == runtime.L.equipmentSlots.MainHandSlot then
            equal(entry.title, runtime.L.profileEmptySlot)
        end
    end
    goBack()
    equal(cell.text, player.name)
    searchFor("")
    choose(dropdowns[4], runtime.L.combatRoles.HEALER)
    equal(cell.text, player.name)
    equal(secondCell.text, "")
    typeLevel(levelInputs[3], "|Hitem:123|h[Spada]|h")
    equal(cell.text, player.name)
    typeLevel(levelInputs[3], "inesistente")
    equal(cell.text, "")
    typeLevel(levelInputs[3], "")
    choose(dropdowns[4], runtime.L.membersAllCombatRoles)
    click(needChips.healer)
    assert(visibleText(directory, runtime.L.membersCanHelpOne))
    equal(cell.text, player.name)
    click(needChips.healer)
    click(all)
    searchFor("Tester01")
    click(row)
    profileText("Offline da 1 ora")
    -- Rows of members without the addon are reserved to the administrator.
    runtime.administratorName = "Nessuno Fixture"
    fire("GUILD_ROSTER_UPDATE")
    tick()
    assert(not shown(profile))
    equal(cell.text, "")
    openRosterProfile = function(name, tab)
        -- The Gilda rail item reopens its last tab; Members is a click away.
        click(assert(activeControl(runtime.L.navigationNames.guild)))
        if mainUi.page ~= "members" then
            click(membersTab)
        end
        searchFor(name)
        click(row)
        profileTab(tab)
    end
end
runtime.administratorName = player.name
fire("GUILD_ROSTER_UPDATE")
world.now = world.now + 1
tick()
admin.scripts.OnClick(admin)
assert(not action.visible)
local automatic = false
for _, widget in ipairs(widgets) do
    if type(widget.text) == "string" and widget.text:find(runtime.L.rankMappingAutomatic, 1, true) then
        automatic = true
    end
end
assert(automatic)
env.SlashCmdList.VIPERIUM("rango 6 0")
equal(action.text, runtime.L.defaultRanks)
assert(action.visible and action.enabled)
assert(adminStatus and not adminStatus.visible)
local detail = mainUi.body
local previouslyShown = mainUi.admin.bannerText.text
equal(previouslyShown, runtime.L.rankMappingSaved)
fire("GUILD_ROSTER_UPDATE")
world.now = world.now + 0.5
tick()
assert(admin.visible and not admin.enabled)
assert(action.visible and action.enabled)
assert(not adminStatus.visible)
equal(mainUi.admin.bannerText.text, previouslyShown)
player.rosterDelayed = true
fire("GUILD_ROSTER_UPDATE")
world.now = world.now + 0.5
tick()
assert(action.visible and not action.enabled)
assert(adminStatus.visible)
equal(mainUi.admin.bannerText.text, previouslyShown)
env.SlashCmdList.VIPERIUM("permesso eventi 5")
assert(lines[#lines]:find(runtime.L.policyInvalid, 1, true))
player.rosterDelayed = false
fire("GUILD_ROSTER_UPDATE")
world.now = world.now + 0.5
tick()
assert(admin.visible and action.visible and action.enabled)
assert(not adminStatus.visible)
equal(mainUi.admin.bannerText.text, previouslyShown)
equal(action.text, runtime.L.defaultRanks)
do
    -- Scaglie given and taken by hand, each with its sign.
    local core, page = mainUi.core, mainUi.admin
    local kept, rows = core.guild.adjustments, {}
    for index, scaglie in ipairs({ 40, -30 }) do
        rows[index] = {
            kind = "C",
            key = core.character .. ":" .. ("0"):rep(16),
            title = "Fuori",
            target = core.character,
            at = index,
            points = 0,
            scaglie = scaglie,
        }
    end
    core.guild.adjustments, page.awardsKept = rows, nil
    page:refresh()
    assert(page.awards:GetText():find(" · Fuori · -30\n", 1, true))
    assert(page.awards:GetText():find(" · Fuori · +40", 1, true))
    core.guild.adjustments, page.awardsKept = kept, nil
end

local function findControl(label)
    for _, widget in ipairs(widgets) do
        if widget.text == label and widget.scripts.OnClick then
            return widget
        end
    end
end

local function pickName(name, result)
    local find = assert(activeControl(runtime.L.pickerSearch))
    for _, widget in ipairs(frames) do
        if widget.kind == "EditBox" and widget.parent == find.parent then
            widget:SetText(name)
            break
        end
    end
    find.scripts.OnClick(find)
    local choice = assert(activeControl(result or name), result or name)
    choice.scripts.OnClick(choice)
end

-- Cumulative diagnostic on the Main-created UI and its real button callback.
if runtime.debugBuild == true and runtime.LiveChecks and runtime.DebugLog then
    local ui = assert(mainUi)
    local reader = runtime.ProfileReader
    local originalProbe, originalReport = reader.dualSpecDiagnostic, runtime.DebugLog.showReport
    local chat = ui.core.platform.api.C_ChatInfo
    local originalSend = chat and chat.SendAddonMessage
    local oldPage = ui.page
    local probeCalls, sends, report = 0, 0, nil
    local calls, nodes, treeReads, configReads, activeReads
    local groupCount, group, configB, stageB, mode, size
    local aID, bID, treeID, nodeBase = 82345671, 82345672, 82345673, 82345700
    local function counted(fn)
        return function(...)
            calls = calls + 1
            assert(calls <= 46, "dual-spec native read quota")
            return fn(...)
        end
    end
    local specs = {
        GetNumSpecGroups = counted(function()
            return groupCount
        end),
        GetActiveSpecGroup = counted(function()
            activeReads = activeReads + 1
            return mode == "changed" and activeReads > 1 and 2 or group
        end),
        GetCombatConfigIDForSpecGroup = counted(function(index)
            return index == 1 and aID or configB
        end),
    }
    local traits = {
        ConfigHasStagedChanges = counted(function(id)
            if id == bID then
                if mode == "staged_late" and activeReads > 1 then
                    return true
                end
                return stageB
            end
            return false
        end),
        GetConfigInfo = counted(function(id)
            assert(id == aID or id == bID)
            configReads = configReads + 1
            return {
                treeIDs = mode == "four_trees" and { treeID, treeID + 1, treeID + 2, treeID + 3 }
                    or { treeID },
            }
        end),
        GetTreeNodes = counted(function(id)
            assert(id >= treeID and id <= treeID + (mode == "four_trees" and 3 or 0))
            treeReads = treeReads + 1
            local list = {}
            local length = mode == "four_trees" and 3 or size
            for i = 1, length do
                list[i] = nodeBase + (id - treeID) * 3 + i
            end
            return list
        end),
        GetNodeInfo = counted(function(configID, nodeID)
            assert(configID == aID or configID == bID)
            assert(nodeID > nodeBase and nodeID <= nodeBase + size)
            nodes = nodes + 1
            assert(nodes <= 24, "dual-spec node quota")
            if mode == "partial" and configID == bID then
                return { ID = nodeID, activeRank = 0 } -- never a purchased rank
            end
            local rank = 0
            if nodeID == nodeBase + 1 and configID == aID then
                rank = 2
            end
            if nodeID == nodeBase + 1 and configID == bID and mode == "equal" then
                rank = 2
            end
            return { ID = nodeID, ranksPurchased = rank, activeRank = 99 }
        end),
    }
    local synthetic = runtime.Platform.new({ C_SpecializationInfo = specs, C_Traits = traits })
    reader.dualSpecDiagnostic = function(platform)
        equal(platform, ui.core.platform)
        probeCalls = probeCalls + 1
        return originalProbe(synthetic)
    end
    if type(originalSend) == "function" then
        chat.SendAddonMessage = function(...)
            sends = sends + 1
            return originalSend(...)
        end
    end
    local function reset(count, second, stage, scenario, length)
        groupCount, group, configB, stageB, mode, size = count, 1, second, stage, scenario, length or 2
        calls, nodes, treeReads, configReads, activeReads = 0, 0, 0, 0, 0
    end
    local function contains(value, needle, seen)
        if type(value) == "string" or type(value) == "number" then
            return tostring(value):find(needle, 1, true) ~= nil
        end
        if type(value) ~= "table" then
            return false
        end
        seen = seen or {}
        if seen[value] then
            return false
        end
        seen[value] = true
        for key, child in pairs(value) do
            if contains(key, needle, seen) or contains(child, needle, seen) then
                return true
            end
        end
        return false
    end
    local ok, err = pcall(function()
        reset(2, bID, false, "different")
        ui:navigate("overview")
        ui:navigate("diagnostics")
        assert(shown(ui.equipCheckButton) and ui.equipCheckButton:IsEnabled())
        equal(probeCalls, 0)
        equal(calls, 0)
        runtime.DebugLog.showReport = function(value, ...)
            report = value
            return originalReport(value, ...)
        end
        local function expect(fields, expectedNodes)
            local before, beforeSends = probeCalls, sends
            report = nil
            ui.equipCheckButton.scripts.OnClick(ui.equipCheckButton)
            equal(probeCalls, before + 1)
            equal(sends, beforeSends)
            local diagnostic = assert(report:match("DUAL_SPEC [^\n]+"))
            local _, occurrences = report:gsub("DUAL_SPEC ", "")
            equal(occurrences, 1)
            for _, field in ipairs(fields) do
                assert((diagnostic .. " "):find(" " .. field .. " ", 1, true), diagnostic)
            end
            equal(nodes, expectedNodes)
            assert(calls <= 46)
            assert(runtime.DebugLog.edit:GetText():find(diagnostic, 1, true))
            if expectedNodes == 0 then
                equal(treeReads, 0)
                equal(configReads, 0)
            end
            for _, id in ipairs({ aID, bID, treeID, nodeBase + 1, nodeBase + 2 }) do
                assert(not report:find(tostring(id), 1, true))
            end
            for _, store in pairs({ env.ViperiumDB, env.ViperiumTestReport, env.ViperiumDebugLog }) do
                assert(not contains(store, "DUAL_SPEC"))
                assert(not contains(store, tostring(aID)))
                assert(not contains(store, tostring(bID)))
            end
        end
        expect({
            "groups=2",
            "distinct=yes",
            "active_read=readable",
            "inactive_read=readable",
            "active_empty=no",
            "inactive_empty=yes",
            "ranks=different",
            "active_unchanged=yes",
            "active_staged=clear",
            "inactive_staged=clear",
        }, 4)
        reset(2, bID, false, "equal")
        expect({ "ranks=equal_sample", "inactive_empty=no" }, 4)
        reset(2, bID, false, "different", 100)
        expect(
            { "active_read=partial", "inactive_read=partial", "inactive_empty=unknown", "ranks=different" },
            24
        )
        reset(2, bID, false, "four_trees", 12)
        expect({ "active_read=readable", "inactive_read=readable", "ranks=different" }, 24)
        equal(calls, 46)
        reset(2, bID, false, "different")
        group = 2
        expect({ "active_empty=yes", "inactive_empty=no", "ranks=different", "active_unchanged=yes" }, 4)
        reset(2, bID, false, "partial")
        expect({ "inactive_read=not_read", "inactive_empty=unknown", "ranks=indeterminate" }, 4)
        reset(1, nil, nil)
        expect({ "groups=1", "distinct=na", "inactive_read=na", "ranks=indeterminate" }, 0)
        reset(nil, bID, false)
        expect({ "groups=unknown", "distinct=unknown", "ranks=indeterminate" }, 0)
        reset(2, nil, false)
        expect({ "distinct=unknown", "inactive_read=not_read" }, 0)
        reset(2, aID, false)
        expect({ "distinct=no", "ranks=indeterminate" }, 0)
        reset(2, bID, nil)
        expect({ "inactive_staged=unknown", "ranks=indeterminate" }, 0)
        reset(2, bID, true)
        expect({ "inactive_staged=staged", "ranks=indeterminate" }, 0)
        reset(2, bID, false, "staged_late")
        expect({ "distinct=yes", "inactive_staged=staged", "active_read=not_read", "ranks=indeterminate" }, 4)
        reset(2, bID, false, "changed")
        expect({
            "active_unchanged=no",
            "distinct=unknown",
            "active_read=not_read",
            "inactive_read=not_read",
            "ranks=indeterminate",
        }, 4)

        local previousCalls, previousNative = probeCalls, calls
        ui:navigate("overview")
        ui.equipCheckButton.scripts.OnClick(ui.equipCheckButton) -- hidden callback must be inert
        ui:navigate("diagnostics")
        ui:refresh()
        equal(probeCalls, previousCalls)
        equal(calls, previousNative)
        assert(not contains(ui.core:report(), "DUAL_SPEC"))
        runtime.DebugLog.showReport = originalReport
        assert(env.ViperiumTestReport)
        equal(ui.action:GetText(), runtime.L.liveChecksExport)
        ui.action.scripts.OnClick(ui.action)
        assert(not runtime.DebugLog.edit:GetText():find("DUAL_SPEC", 1, true))
        equal(probeCalls, previousCalls)
        equal(calls, previousNative)
    end)
    reader.dualSpecDiagnostic, runtime.DebugLog.showReport = originalProbe, originalReport
    if type(originalSend) == "function" then
        chat.SendAddonMessage = originalSend
    end
    ui:navigate(oldPage)
    assert(ok, err)
end

if runtime.ForeverProbe then
    -- Privacy scan of the whole "Raccogli diagnostica" report with the
    -- Forever probe appended: no guild name or hash, no member names, no
    -- GUIDs, no realm; the probe lines carry no character name at all.
    local ui, originalReport, report = mainUi, runtime.DebugLog.showReport, nil
    local oldPage = ui.page
    ui:navigate("diagnostics")
    runtime.DebugLog.showReport = function(value, ...)
        report = value
        return originalReport(value, ...)
    end
    ui.equipCheckButton.scripts.OnClick(ui.equipCheckButton)
    runtime.DebugLog.showReport = originalReport
    ui:navigate(oldPage)
    assert(report and report:find("\nPROBE header | v=" .. runtime.version, 1, true), "probe missing")
    local probeLines = 0
    for _ in report:gmatch("\nPROBE [^\n]*") do
        probeLines = probeLines + 1
    end
    assert(probeLines > 10 and probeLines <= 150, "probe lines: " .. probeLines)
    local plain = report:lower()
    local guild = addon.trim(world.guildName)
    for _, secret in ipairs({
        guild,
        world.guildName,
        addon.Auth.nameDigest(world.guildName),
        runtime.configuredGuildHash,
        string.rep("a", 64),
    }) do
        assert(not plain:find(secret:lower(), 1, true), "report leaks guild data: " .. secret)
    end
    assert(not report:find("Player%-%d+%-%x+"), "report leaks a GUID")
    assert(not plain:find("realm", 1, true))
    for index, member in ipairs(world.players) do
        local text = table.concat({ report:match("(\nPROBE .*)$") or "" }, "")
        if index ~= player.index then
            assert(
                not plain:find(member.name:lower(), 1, true),
                "report leaks a member name: " .. member.name
            )
        end
        assert(not text:find(member.name, 1, true), "probe leaks a character name: " .. member.name)
        assert(not text:find(member.guid, 1, true))
    end
end

assert(loadfile("tests/equip_per_me_r2.lua"))()(runtime, mainUi, world, fire, tick)
assert(loadfile("tests/equip_per_me_manual.lua"))()(runtime, mainUi, fire)
assert(loadfile("tests/equip_per_me_slots.lua"))()(runtime, mainUi)
local upgrades = assert(findControl(runtime.L.upgrades))
assert(upgrades.visible)
do
    -- One navigation entry for the equipment page; no separate sources tab.
    local count = 0
    for _, widget in ipairs(widgets) do
        if widget.parent == upgrades.parent and widget.marker then
            count = count + (widget:GetText() == runtime.L.upgrades and 1 or 0)
        end
    end
    equal(count, 1)
end
upgrades.scripts.OnClick(upgrades)
-- The equipment page opens on the worn pieces; the longer lists are one click
-- away and the bar leads back.
do
    local view = mainUi.upgrades
    assert(view:onBoard() and view.board.frame:IsShown() and view:shellPath() == nil)
    assert(#view.boardModel.slots >= #runtime.EquipmentChoices.slots)
    assert(not view.chips:IsShown() and not view.table:IsShown())
    local lists = assert(activeControl(runtime.L.equipmentLists))
    lists.scripts.OnClick(lists)
    assert(not view.board.frame:IsShown() and view.table:IsShown() and #view:shellPath() == 2)
    assert(activeControl(runtime.L.upgradeChipArtisans))
    view:shellPath()[1].open()
    assert(view:onBoard() and view.board.frame:IsShown())
    view:showLists()
end
do
    local ctx = {
        runtime = runtime,
        equal = equal,
        activeControl = activeControl,
        shown = shown,
        fire = fire,
        env = env,
        tick = tick,
    }
    assert(loadfile("tests/recovery_ui_events.lua"))("equipment-active-hands")(ctx)
end
-- A comparison as the engine gives it, from the numbers that matter here.
local function compared(fields, scale)
    local result = { baseline = 10, changes = {}, replace = { fields.slot }, equipped = {}, temporary = {} }
    for key, value in pairs(fields) do
        result[key] = value
    end
    result.value = result.baseline + result.delta
    return runtime.Upgrade.describe(result, { scale = scale, level = 60 }, true)
end
do
    local originalItems = env.C_Item
    env.C_Item = {
        GetItemIconByID = function(id)
            return 1000 + id
        end,
    }
    local parent = makeWidget()
    local view = runtime.UpgradeView.new({ platform = runtime.Platform.new(env) }, parent, makeWidget())
    local link = "|Hitem:11:72:0|h[Stivali di prova]|h"
    local owned = { comparison = compared({ item = { id = 11, link = link, name = "Stivali" }, delta = 2 }) }
    local reward = { comparison = compared({ item = { id = 13, name = "Bastone" }, delta = 1 }) }
    view.personalProjection = {
        pages = {
            {
                { section = runtime.L.upgradeAvailableNow },
                owned,
                { section = runtime.L.upgradeToAcquire },
                reward,
            },
            { { section = runtime.L.upgradeToAcquire }, reward },
            { { section = runtime.L.upgradeToAcquire } },
        },
    }
    view:refreshList()
    local itemButton = view.rows[2].control
    equal(itemButton.itemIcon.texture, 1011)
    equal(view.rows[4].control.itemIcon.texture, 1013)
    assert(not view.rows[1].control.itemIcon:IsShown())
    itemButton.scripts.OnEnter(itemButton)
    equal(env.GameTooltip.link, link)
    -- A row reused for another item (the list made again) changes its icon
    -- and the tooltip it holds, and hides both under a heading.
    view.personalProjection = { pages = { { { section = runtime.L.upgradeToAcquire }, reward } } }
    view:refreshList()
    equal(itemButton.itemIcon.texture, 1013)
    equal(env.GameTooltip.link, "item:13")
    view.personalProjection = {
        pages = { { { section = runtime.L.upgradeToAcquire }, { section = runtime.L.upgradeAvailableNow } } },
    }
    view:refreshList()
    assert(not itemButton.itemIcon:IsShown())
    assert(not env.GameTooltip:IsShown())
    parent:Hide()
    env.C_Item = originalItems
end
do
    -- "Per fonte" regroups the slot pages by source, best gain first, with
    -- the action on the group header; a header click folds the group.
    local L = runtime.L
    local parent = makeWidget()
    local view = runtime.UpgradeView.new({ platform = runtime.Platform.new(env) }, parent, makeWidget())
    view.grouping = "source"
    local quest = { kind = "quest", id = 999401, name = "Fixture grouped quest" }
    local function entry(id, slot, delta, source)
        return {
            input = "item:" .. id,
            kind = not source and "bags" or nil,
            source = source,
            comparison = compared({ slot = slot, item = { id = id, name = "Fixture " .. id }, delta = delta }),
        }
    end
    local bag, small, big =
        entry(21, "HandsSlot", 2), entry(22, "HeadSlot", 1, quest), entry(23, "FeetSlot", 5, quest)
    view.personalProjection = { pages = { { { section = "A" }, bag, small }, { { section = "B" }, big } } }
    view:refreshList()
    equal(view.rows[1].heading:GetText(), L.upgradeSources.quest)
    equal(view.rows[1].groupMeta:GetText(), L.upgradeGroupMany:format(2))
    equal(view.visible[2], big)
    equal(view.visible[3], small)
    equal(view.rows[4].heading:GetText(), L.upgradeSources.bags)
    -- Only the group with the best item starts open; a click opens another.
    equal(view.visible[5], nil)
    view.rows[4].headingHit.scripts.OnMouseUp(view.rows[4].headingHit)
    equal(view.visible[5], bag)
    assert(view.rows[1].groupAction:IsShown() and not view.rows[2].action:IsShown())
    equal(view.rows[1].groupAction:GetText(), L.upgradeViewQuest)
    equal(view.rows[2].title:GetText(), "Fixture 23")
    do
        local listed = view.visible[2]
        local result = listed.comparisonResult or listed.comparison
        equal(view.rows[2].gain:GetText(), addon.ComparisonPresentation.brief(result))
    end
    view.rows[1].headingHit.scripts.OnMouseUp(view.rows[1].headingHit)
    equal(view.visible[1].group.key, "quest")
    equal(view.visible[2].section, L.upgradeSources.bags)
    view.grouping = "slot"
    view:refreshList()
    -- The slot with the best gain comes first, then each slot by gain.
    equal(view.visible[2], big)
    equal(view.visible[4], bag)
    equal(view.visible[5], small)
    parent:Hide()
end
do
    local parent = makeWidget()
    local comparison = runtime.UpgradeComparisonView.new(runtime.Platform.new(env), parent)
    local fields = {
        slot = "MainHandSlot",
        replace = { "MainHandSlot", "SecondaryHandSlot" },
        item = { id = 13, name = "Bastone", link = "|Hitem:13|h[Bastone]|h" },
        equipped = {
            MainHandSlot = { id = 11, name = "Spada" },
            SecondaryHandSlot = { id = 12, name = "Scudo" },
        },
        delta = 9,
        changes = { spellPower = { delta = 28, points = 28 }, weaponDps = { delta = -11.5, points = 0 } },
    }
    comparison:render(compared(fields, "caster"))
    comparison:arrange(620)
    equal(comparison.current.rows[1].name:GetText(), "Spada")
    equal(comparison.current.rows[2].name:GetText(), "Scudo")
    equal(comparison.candidate.rows[1].name:GetText(), "Bastone")
    assert(comparison.current.rows[2]:IsShown())
    assert(comparison.candidate.frame.point[2] > 0)
    assert(
        comparison.body
            :GetText()
            :find(runtime.L.upgradeRawStat:format(runtime.L.upgradeStats.weaponDps, "-11,5"), 1, true)
    )
    comparison:arrange(440)
    equal(comparison.candidate.frame.point[2], 0)
    assert(comparison.candidate.frame.point[3] < comparison.current.frame.point[3])
    fields.replace[2], fields.equipped.SecondaryHandSlot = nil, nil
    fields.equipped.MainHandSlot = { id = 14, name = "Martello", invType = "INVTYPE_2HWEAPON" }
    fields.item.invType = "INVTYPE_2HWEAPON"
    fields.offhandCovered = true
    fields.changes = { dodge = { delta = 12, points = 8.5 } }
    fields.ratingFactors = { dodge = 1 / 12 }
    comparison:render(compared(fields, "feralBear"))
    equal(comparison.current.rows[2].name:GetText(), runtime.L.upgradeOffhandCovered)
    equal(comparison.current.rows[2].detail:GetText(), runtime.L.equipmentSlots.SecondaryHandSlot)
    local twoHanded = runtime.L.upgradeTwoHanded
    equal(comparison.candidate.rows[1].detail:GetText():sub(1, #twoHanded), twoHanded)
    assert(comparison.body:GetText():find("Dodge: +1%", 1, true))
    assert(comparison.body:GetText():find(runtime.L.upgradeModes.feralBear, 1, true))
    fields.caps = { hit = { current = 7.5, after = 8.5, cap = 8 } }
    comparison:render(compared(fields, "feralBear"))
    assert(
        comparison.body
            :GetText()
            :find(runtime.L.upgradeCapLine:format(runtime.L.upgradeCapStats.hit, "7,5", "8,5", "8"), 1, true)
    )
    fields.caps, fields.capUnknown = {}, true
    comparison:render(compared(fields, "feralBear"))
    assert(comparison.summary:IsShown())
    fields.caps, fields.capUnknown = nil, nil
    fields.partialAlternative = compared({
        slot = "SecondaryHandSlot",
        item = fields.item,
        delta = 15,
        baseline = 3,
        combinationPartial = true,
    }, "feralBear")
    comparison:render(compared(fields, "feralBear"))
    assert(
        comparison.body:GetText():find(
            runtime.L.comparisonAlternativeDetail:format(
                runtime.L.equipmentSlots.SecondaryHandSlot,
                "+15 punti",
                "3",
                "18"
            ),
            1,
            true
        )
    )
    assert(comparison.body:GetText():find(runtime.L.upgradeHandConditional, 1, true))
    fields.partialAlternative = nil
    fields.combinationPartial, fields.deltaPartial, fields.partial = true, true, true
    local result = compared(fields, "feralBear")
    comparison:render(result)
    assert(comparison.summary:GetText():find(runtime.ComparisonPresentation.gain(result), 1, true))
    assert(comparison.body:GetText():find(runtime.L.upgradeHandConditional, 1, true))
    parent:Hide()
end
assert(loadfile("tests/comparison_views.lua"))(runtime, env, makeWidget, equal)
-- The comparisons of upgrade_evidence.lua again, drawn on the page.
local evidence = assert(loadfile("tests/upgrade_evidence.lua"))(addon, World, equal, function() end, copyTree)
evidence(function(core, id, expected, partial)
    local host = makeWidget()
    local view = runtime.UpgradeView.new({
        platform = core.platform,
        character = core.character,
        upgrades = core.upgrades,
        verified = function()
            return core:verified()
        end,
        activities = {
            snapshot = function()
                return nil, false
            end,
        },
        gearOffers = {},
    }, host, makeWidget())
    view:load("personal")
    local index, entry
    for i, row in ipairs(view.visible) do
        if row.id == id then
            index, entry = i, row
            break
        end
    end
    assert(entry, "inventory candidate missing from personal projection: " .. id)
    equal(entry.kind, "bags")
    local result = entry.comparison
    equal(result.deltaRaw, expected.deltaRaw)
    equal(result.dataConfidence, expected.dataConfidence)
    equal(result.partial or result.deltaPartial, partial)
    local widget = view.rows[index]
    assert(widget.control:IsShown() and widget.title:IsShown() and widget.detail:IsShown())
    local title, rowDetail = widget.title:GetText(), widget.detail:GetText()
    assert(title ~= "" and widget.gain:IsShown() and widget.gain:GetText() ~= "")
    assert(not rowDetail:lower():find("stima", 1, true))
    equal(entry.input, result.item.link)
    widget.control.scripts.OnClick(widget.control)
    equal(view.screen, "compare")
    equal(view.query, entry.input)
    equal(view.result, result)
    local summary = view.comparison.summary:GetText()
    assert(summary:find(runtime.L.comparisonCapacityPositive, 1, true))
    assert(summary:find(runtime.ComparisonPresentation.gain(result), 1, true))
    host:Hide()
end, function(core, result, values, forbidden)
    local host = makeWidget()
    local view = runtime.UpgradeComparisonView.new(core.platform, host)
    view:render(result)
    local body = view.body:GetText()
    local heading = runtime.L.upgradeShieldBlockValue:match("^(.-)%%s")
    if result.blockValueScored then
        -- Engine 5 tank tables score block value: it is a stat line, never
        -- the line beside the score.
        assert(not values and not forbidden)
        assert(not body:find(heading, 1, true), body)
        local change = result.changes.blockValue
        if change and change.delta ~= 0 then
            assert(body:find(runtime.L.upgradeStats.blockValue .. ":", 1, true), body)
        end
    elseif values then
        assert(body:find(heading .. values, 1, true), body)
    else
        assert(not body:find(heading, 1, true), body)
    end
    if forbidden then
        assert(not body:find(heading .. forbidden, 1, true), body)
    end
    if result.changes.armor and result.changes.armor.delta ~= 0 then
        assert(body:find(runtime.L.upgradeStats.armor, 1, true), body)
    end
    host:Hide()
end, function(core, result, warn)
    local host = makeWidget()
    local view = runtime.UpgradeComparisonView.new(core.platform, host)
    view:render(result)
    equal(not not view.body:GetText():find(runtime.L.comparisonMutilateDaggers, 1, true), not not warn)
    host:Hide()
end, function(core, result, note)
    local host = makeWidget()
    local view = runtime.UpgradeComparisonView.new(core.platform, host)
    view:render(result)
    equal(not not view.body:GetText():find(runtime.L.comparisonStriderKickMelee, 1, true), not not note)
    host:Hide()
end)
openRosterProfile("Tester03", runtime.L.profileOpenEquipment)
local compareProfile = assert(activeControl(runtime.L.upgradeCompare))
assert(compareProfile.visible)
compareProfile.scripts.OnClick(compareProfile)
local showProfileComparison = false
for _, widget in ipairs(widgets) do
    if
        type(widget.text) == "string"
        and widget.text:find(runtime.L.upgradeMember:format("Tester03 Fixture"), 1, true)
    then
        showProfileComparison = true
    end
end
assert(showProfileComparison)
local crafting = assert(findControl(runtime.L.crafting))
assert(crafting.visible)
crafting.scripts.OnClick(crafting)
do
    -- The artisan profile is a tab of Artigianato.
    local profileButton = assert(mainUi.tabs["crafting#registration"])
    assert(shown(profileButton))
    profileButton.scripts.OnClick(profileButton)
    local card
    for _, widget in ipairs(widgets) do
        if widget.text == "Forgiatura" and shown(widget) and widget.parent.toggle then
            card = widget.parent
        end
    end
    assert(card and card.state.text == runtime.L.craftNotRegistered)
    local professions = card.parent
    local scroll = professions.parent
    for _, width in ipairs({ 460, 855 }) do
        scroll:SetWidth(width)
        scroll.scripts.OnSizeChanged(scroll, width)
        equal(professions:GetWidth(), width)
        equal(card:GetWidth(), width)
    end
    -- One switch for every profession with recipes.
    local accept = mainUi.crafting.acceptStrip.toggle
    accept.scripts.OnClick(accept)
    equal(card.state.text, runtime.L.craftRegistered)
    assert(shown(accept) and accept:GetChecked())
    accept.scripts.OnClick(accept)
    equal(card.state.text, runtime.L.craftNotRegistered)
    -- The page's own tabs are gone: the shell tab strip holds Ordini and Ricette.
    equal(mainUi.crafting.tabs, nil)
    -- The profile button only opens: a second click stays on the profile.
    profileButton.scripts.OnClick(profileButton)
    assert(shown(card) and mainUi.crafting.screen == "registration")
    -- Ordini, Artigianato in the rail and the way back from another tab all
    -- lead to the orders.
    local orders, recipesTab = mainUi.tabs.crafting, mainUi.tabs.recipeExchange
    for _, back in ipairs({
        { orders },
        { mainUi.railItems.crafting or crafting },
        { recipesTab, orders },
    }) do
        profileButton.scripts.OnClick(profileButton)
        assert(shown(card))
        for _, control in ipairs(back) do
            control.scripts.OnClick(control)
        end
        equal(mainUi.page, "crafting")
        equal(mainUi.crafting.screen, "board")
        assert(not shown(card))
    end
end
do
    local nativeItems, nativeBind = env.C_Item, env.Enum.ItemBind
    local names = { [101] = "Guanti artigiani", [102] = "Tela di lino", [103] = "Ricetta non offerta" }
    env.Enum.ItemBind = { None = 0, OnEquip = 2, OnUse = 3 }
    env.C_Item = {
        GetItemIDForItemInfo = function(name)
            for id, item in pairs(names) do
                if item == name then
                    return id
                end
            end
        end,
        GetItemNameByID = function(id)
            return names[id]
        end,
        GetItemInfo = function(input)
            local id = tonumber(input) or type(input) == "string" and tonumber(input:match("item:(%d+)"))
            if names[id] then
                return names[id],
                    ("|Hitem:%d|h[%s]|h"):format(id, names[id]),
                    1,
                    10,
                    1,
                    nil,
                    nil,
                    1,
                    nil,
                    nil,
                    0,
                    0,
                    0,
                    0
            end
        end,
    }
    local _, craftingGuild = next(env.ViperiumDB.guilds)
    local supplier = world.players[11].guid
    local supplierProfile = runtime.Store.remoteProfile(craftingGuild, supplier, true)
    supplierProfile.professions = { values = { { id = 165 }, { id = 185 } } }
    supplierProfile.recipes = {
        [165] = {
            name = "Conciatura",
            values = { [410] = { name = names[101], output = { item = 101, minimum = 1, maximum = 1 } } },
        },
        [185] = {
            name = "Cucina",
            values = { [420] = { name = names[103], output = { item = 103, minimum = 1, maximum = 1 } } },
        },
    }
    local craftData = craftingGuild.crafting or { shared = {}, personal = {}, artisans = {}, intents = {} }
    craftingGuild.crafting = craftData
    craftData.artisans[supplier] = { [165] = { active = true, revision = 1 } }
    local function click(label)
        local button = assert(activeControl(label), label)
        button.scripts.OnClick(button)
    end
    local newOrder = assert(activeControl(runtime.L.craftNew))
    local pane = mainUi.crafting.pane
    newOrder.scripts.OnClick(newOrder)
    local offer
    for _, widget in ipairs(frames) do
        if widget.entry and widget.metas and shown(widget) then
            equal(widget.cells.item:GetText(), "Guanti artigiani")
            equal(widget.metas.item:GetText(), "Conciatura")
            offer = widget
        end
    end
    assert(offer)
    equal(mainUi.crafting:shellTab(), "catalog")
    offer.order.scripts.OnClick(offer.order)
    equal(mainUi.crafting.recipeCard.name.text, "Guanti artigiani")
    equal(#mainUi.crafting:shellPath(), 2)
    -- The order beside its materials, or above them on a narrow page.
    pane.scripts.OnSizeChanged(pane, 860, 560)
    equal(mainUi.crafting.draftNarrow, false)
    pane.scripts.OnSizeChanged(pane, 470, 355)
    equal(mainUi.crafting.draftNarrow, true)
    mainUi.crafting.inputs.notes:SetText("Note di prova")
    assert(shown(mainUi.crafting.materialChoice))
    click(runtime.L.craftAddShort)
    pickName("Tela di lino")
    click(runtime.L.craftSaveMaterial)
    -- Saving returns to the form, where the material says how many of it the
    -- player brings.
    assert(activeControl("Tela di lino"))
    local material = mainUi.crafting.draftRows[1]
    env.C_Item.GetItemCount = function()
        return 0
    end
    click(runtime.L.craftSupply.share)
    equal(material.mine.value.text, "0")
    material.mine.more.scripts.OnClick(material.mine.more)
    equal(material.mine.value.text, "1")
    equal(material.have.text, runtime.L.craftHaveSomeOne:format(0))
    material.mine.less.scripts.OnClick(material.mine.less)
    equal(material.have.text, runtime.L.craftArtisanCovers)
    local create = assert(activeControl(runtime.L.craftCreateSubmit))
    create.scripts.OnClick(create)
    local unavailable = false
    for _, widget in ipairs(widgets) do
        unavailable = unavailable or widget.text == runtime.L.unavailable and shown(widget)
    end
    assert(unavailable)
    player.registerCode = 0
    fire("GUILD_ROSTER_UPDATE")
    world.now = world.now + 31
    tick()
    create.scripts.OnClick(create)
    local saved = false
    for _, guild in pairs(env.ViperiumDB.guilds) do
        for _, order in pairs(guild.crafting and guild.crafting.shared or {}) do
            if order.item == 101 then
                equal(order.materials[1].item, 102)
                equal(order.profession, 165)
                equal(order.recipe, 410)
                equal(order.reason, "")
                equal(order.notes, "Note di prova")
                saved = true
            end
        end
    end
    assert(saved)
    -- The new order opens on its detail: steps, the order seal and its history.
    local craftingView = mainUi.crafting
    equal(craftingView.screen, "detail")
    local function backToOrders()
        craftingView:shellPath()[1].open()
    end
    equal(craftingView:shellPath()[2].text, runtime.L.craftOrderOf:format(player.name))
    equal(craftingView.detailName.text, "Guanti artigiani")
    equal(craftingView.nodes[1].mark.text, "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t")
    equal(craftingView.nodes[2].mark.text, "2")
    equal(craftingView.materialsFor.text, runtime.L.craftMaterialsForOne)
    -- The narrow page shows one panel at a time: the history is a link away.
    assert(not shown(craftingView.timeline[1]))
    click(runtime.L.craftHistoryTitle)
    assert(shown(craftingView.timeline[1]) and not shown(craftingView.nodes[1]))
    click(runtime.L.craftProgress)
    -- Back on the list the order wears its state; a click opens it in place.
    backToOrders()
    click(runtime.L.craftAllShort)
    pane.scripts.OnSizeChanged(pane, 900, 500)
    local board = craftingView.board
    local row = board.table.rows[1]
    assert(shown(row))
    equal(row.cells.item.text, "Guanti artigiani")
    equal(row.cells.state.text, runtime.L.craftStateChips.open)
    assert(not board.detail:IsShown())
    row.scripts.OnClick(row)
    equal(craftingView.screen, "board")
    assert(board.detail:IsShown() and board.notes.text == runtime.L.craftQuoted:format("Note di prova"))
    -- What cannot be undone asks first.
    click(runtime.L.craftActionNames.cancel)
    assert(board.confirm:IsShown())
    board.confirm.buttons[1].scripts.OnClick(board.confirm.buttons[1])
    assert(not board.confirm:IsShown())
    click(runtime.L.craftWholeOrder)
    equal(craftingView.screen, "detail")
    assert(shown(craftingView.timeline[1]) and shown(craftingView.nodes[1]))
    -- An action that records an amount is chosen among the others and done in
    -- the box of the next step, where the amount can be changed.
    local service, me, serial = mainUi.core.crafting, mainUi.core.character, 0
    local function open(fields)
        serial = serial + 1
        local at = env.GetServerTime()
        local made = {
            id = ("%016x"):format(serial),
            owner = supplier,
            item = 101,
            recipe = 410,
            profession = 165,
            quantity = 5,
            method = 1,
            status = "assigned",
            reason = "",
            notes = "",
            created = at,
            changed = at,
            expires = at + 86400,
            revision = 1,
            generation = 1,
            sent = 0,
            received = 0,
            materials = {},
        }
        for key, value in pairs(fields) do
            made[key] = value
        end
        craftData.shared[runtime.Order.key(made.owner, made.id)] = made
        service.listCache = nil
        craftingView:selectOrder(made)
        return made
    end
    local function box()
        local step = shown(craftingView.nextBox) and craftingView.detailStep
        local amount = shown(craftingView.quantity) and craftingView.quantity:GetText()
        return step and step.action, amount or nil
    end
    local function record()
        craftingView.detailPrimary.scripts.OnClick(craftingView.detailPrimary)
    end
    local function intent(made)
        return service:pendingFor(made).packet:match("^A|%x+|%d+|(%a+|%d+|%d+)|")
    end
    local actionNames = runtime.L.craftActionNames
    -- The requester got two of five in person; on a narrow page the button is
    -- under the other link.
    pane.scripts.OnSizeChanged(pane, 470, 500)
    local handed = open({ owner = me, assignee = supplier })
    equal(box(), false)
    click(runtime.L.craftHistoryTitle)
    click(actionNames.receive)
    local current, amount = box()
    equal(current .. amount, "receive5")
    craftingView.quantity:SetText("2")
    record()
    equal(handed.received, 2)
    equal(craftingView.chosenAction, nil)
    pane.scripts.OnSizeChanged(pane, 900, 500)
    -- The artisan hands over at once; what came back is recorded the same way.
    local made = open({ assignee = me })
    equal(box(), "work")
    click(actionNames.sent)
    equal(select(2, box()), "5")
    record()
    equal(intent(made), "sent|5|0")
    made = open({ assignee = me, method = 2, sent = 5 })
    equal(select(2, craftingView.nodes[4].mark.text:gsub("ReadyCheck%-Ready", "")), 1)
    click(actionNames.returned)
    craftingView.quantity:SetText("1")
    record()
    equal(intent(made), "returned|1|0")
    -- A claim takes nothing from the box of the order seen before.
    open({ assignee = me, status = "working" })
    equal(select(2, box()), "5")
    backToOrders()
    local claimed = open({ status = "open" })
    service.eligible = function()
        return true
    end
    craftingView:show("board")
    craftingView:runStep(claimed, craftingView:nextStep(claimed), true)
    service.eligible = nil
    equal(intent(claimed), "claim|0|0")
    -- Materials: what went back is missing again, and the selected one rules.
    local function needs(item, needed, promised, received, returned)
        return { item = item, needed = needed, promised = promised, received = received, returned = returned }
    end
    made = open({ assignee = me, materials = { needs(102, 10, 10, 10, 10), needs(103, 4, 1, 0, 0) } })
    equal(runtime.CraftingBoardView.materialState(made), runtime.L.craftMaterialsArrived:format(0, 11))
    equal(craftingView.materialRows[1].count.text, "0/10")
    current, amount = box()
    equal(current .. amount, "material10")
    craftingView.materialRows[2].scripts.OnClick(craftingView.materialRows[2])
    equal(select(2, box()), "1")
    equal(craftingView.nextText.text, runtime.L.craftStepMissingOne:format(names[103]))
    record()
    equal(intent(made), "material|1|2")
    -- Released with materials outstanding: they come back before anybody else
    -- takes the order.
    made = open({
        owner = me,
        status = "open",
        materialHolder = supplier,
        materials = { needs(102, 10, 10, 10, 4) },
    })
    current, amount = box()
    equal(current .. amount, "refund6")
    record()
    equal(made.materials[1].returned, 10)
    equal(box(), false)
    -- The mail waits for something to ship.
    for _, case in ipairs({ { "assigned", 0, "work" }, { "assigned", 1, "mail" }, { "working", 0, "mail" } }) do
        env.C_Item.GetItemCount = function()
            return case[2]
        end
        open({ assignee = me, method = 0, status = case[1] })
        equal(box(), case[3])
    end
    backToOrders()
    -- A new quantity keeps what the player brings: all of it, or as many.
    craftingView:applyRecipe({
        item = 101,
        recipe = 410,
        profession = 165,
        name = names[101],
        output = {
            item = 101,
            minimum = 1,
            maximum = 1,
            materials = {
                { quantity = 2, options = { { id = 102 } } },
                { quantity = 6, options = { { id = 103 } } },
            },
        },
    })
    craftingView.supply = "share"
    craftingView:sharePromises()
    craftingView:show("create")
    local bring = craftingView.draftRows
    bring[1].mine.more.scripts.OnClick(bring[1].mine.more)
    bring[1].mine.more.scripts.OnClick(bring[1].mine.more)
    bring[2].mine.more.scripts.OnClick(bring[2].mine.more)
    local quantity = craftingView.inputs.quantity
    quantity:SetText("5")
    quantity.scripts.OnTextChanged(quantity)
    local brought = craftingView.formMaterials
    equal(brought[1].promised .. "/" .. brought[1].needed, "10/10")
    equal(brought[2].promised .. "/" .. brought[2].needed, "1/30")
    -- An artisan who registers meanwhile is counted.
    equal(#craftingView:suppliers(), 1)
    local another = world.players[10].guid
    runtime.Store.remoteProfile(craftingGuild, another, true).recipes = supplierProfile.recipes
    craftingGuild.remoteProfiles[another].professions = supplierProfile.professions
    service:acceptRegistration(another, 165, 1, true)
    equal(#craftingView:suppliers(), 2)
    craftData.artisans[another], craftingGuild.remoteProfiles[another] = nil, nil
    craftingView:show("board")
    for key, order in pairs(craftData.shared) do
        if order.id:match("^0000") then
            craftData.shared[key], service.pending[key] = nil, nil
        end
    end
    service.listCache = nil
    env.C_Item, env.Enum.ItemBind = nativeItems, nativeBind
end
player.registerCode = 0
fire("GUILD_ROSTER_UPDATE")
world.now = world.now + 1
tick()
if runtime.LiveChecks then
    env.SlashCmdList.VIPERIUM("diagnosi")
    tick()
    equal(action:GetText(), runtime.L.liveChecksExport)
    local visibleStatus = false
    for _, widget in ipairs(widgets) do
        visibleStatus = visibleStatus
            or (
                widget.visible
                and type(widget.text) == "string"
                and widget.text:find(runtime.L.liveChecksActive, 1, true)
            )
    end
    assert(visibleStatus)
    -- Every page that the menu opens has its place in the report.
    local report = { started = 1, pages = {} }
    for key in pairs(mainUi.tabs) do
        local page = key:match("^[^#]+")
        runtime.LiveChecks.observePage(report, page, 700, 1)
        assert(report.pages[page], page)
    end
    for page, layout in pairs(runtime.LiveChecks.restorePages(report.pages)) do
        equal(report.pages[page], layout)
        report.pages[page] = nil
    end
    equal(next(report.pages), nil)
end
local recipeExchange = assert(mainUi.tabs.recipeExchange)
upgrades.scripts.OnClick(upgrades)
do
    -- From the 2.18 checkpoint: the comparison of a personal row keeps a link
    -- back to the activity that offers the item.
    local view = assert(mainUi.upgrades)
    local projection, initial = view.personalProjection, view.initial
    local source = { kind = "quest", id = 999495, name = "Fixture navigation quest" }
    local data = {
        input = "item:11",
        source = source,
        comparison = compared({
            slot = "HeadSlot",
            item = { id = 11, name = "Fixture improvement" },
            delta = 2,
        }),
    }
    view.personalProjection, view.initial = { pages = { { data } } }, nil
    view:refreshList()
    assert(shown(view.rows[1].control))
    view:comparePersonalEntry(data)
    equal(view.screen, "compare")
    equal(view.origin, source)
    assert(shown(view.sourceButton))
    equal(view.sourceButton:GetText(), runtime.L.upgradeViewQuest)
    -- Quest sources open in Progressione › Esperienza.
    local activityView = runtime.RewardExperienceView
    local showRecommendation, seen = activityView.showRecommendation, nil
    activityView.showRecommendation = function(self, target)
        seen = target
        return showRecommendation(self, target)
    end
    view.sourceButton.scripts.OnClick(view.sourceButton)
    activityView.showRecommendation = showRecommendation
    equal(seen, source)
    assert(not shown(view.pane))
    view.personalProjection, view.initial = projection, initial
    -- The navigation entry opens the personal list again (2.31 line).
    upgrades.scripts.OnClick(upgrades)
    equal(view.screen, "personal")
end
-- Guild gear offers open from the "In gilda" sub-view.
mainUi.upgrades:showLists()
local gearOffers = assert(activeControl(runtime.L.upgradeChipGuild))
gearOffers.scripts.OnClick(gearOffers)
assert(activeControl(runtime.L.gearOfferChoose))
do
    local oldItems, oldClass = env.C_Item, env.Enum.ItemClass
    local oldRecipeInfo = env.C_TradeSkillUI.GetRecipeInfo
    local oldRecipeProfession = env.C_TradeSkillUI.GetProfessionInfoByRecipeID
    local catalogue = runtime.RecipeItems[164]
    runtime.RecipeItems[164] = { 25001 }
    env.Enum.ItemClass = { Recipe = 9 }
    env.C_Item = {
        GetItemInfoInstant = function(id)
            if id == 25001 then
                return id, nil, nil, nil, nil, 9, 4
            end
        end,
        GetItemSpell = function()
            return nil, 25002
        end,
        GetItemNameByID = function()
            return "Progetto del collaudo"
        end,
    }
    env.C_TradeSkillUI.GetRecipeInfo = function()
        return { learned = false }
    end
    env.C_TradeSkillUI.GetProfessionInfoByRecipeID = function()
        return { parentProfessionID = 164 }
    end
    recipeExchange.scripts.OnClick(recipeExchange)
    -- A table row: name, then where to find the recipe, then its one action.
    local missing = assert(activeControl("Progetto del collaudo"))
    equal(missing.where.text, runtime.L.recipeNoOffer)
    -- Rank groups: an unknown rank sits with Artisan, open while the
    -- character's own group is empty; a click closes and opens it.
    local artisan =
        assert(activeControl(runtime.L.recipeTierGroup:format(runtime.L.recipeTiers[4], 226, 300)))
    artisan.scripts.OnClick(artisan)
    assert(not activeControl("Progetto del collaudo"))
    artisan.scripts.OnClick(artisan)
    assert(activeControl("Progetto del collaudo"))
    -- Column captions sort: a first click by the column, a second reverses.
    local byName = assert(activeControl(runtime.L.recipeColumnRecipe))
    byName.scripts.OnClick(byName)
    equal(mainUi.recipeExchange.sort.field, "name")
    equal(mainUi.recipeExchange.sort.descending, false)
    byName.scripts.OnClick(byName)
    equal(mainUi.recipeExchange.sort.descending, true)
    local request = assert(activeControl(runtime.L.recipeCreateWish))
    request.scripts.OnClick(request)
    local search = mainUi.recipeExchange.search
    assert(shown(search))
    search:SetText("nessuna corrispondenza")
    search.scripts.OnTextChanged(search, true)
    assert(not activeControl(runtime.L.recipeCreateWish))
    search:SetText("")
    search.scripts.OnTextChanged(search, true)
    missing.scripts.OnClick(missing)
    local exchange = mainUi.recipeExchange
    assert(shown(exchange.side) and exchange.detailName.text == "Progetto del collaudo")
    runtime.RecipeItems[164] = catalogue
    env.C_Item, env.Enum.ItemClass = oldItems, oldClass
    env.C_TradeSkillUI.GetRecipeInfo = oldRecipeInfo
    env.C_TradeSkillUI.GetProfessionInfoByRecipeID = oldRecipeProfession
end
local calendarTab = assert(findControl(runtime.L.calendar))
calendarTab.scripts.OnClick(calendarTab)
do
    -- The calendar opens on the agenda; the events of the game are in the month.
    local month = assert(activeControl(runtime.L.calendarModes.month))
    month.scripts.OnClick(month)
end
env.C_Calendar = {
    OpenCalendar = function() end,
    GetMonthInfo = function()
        local year, month = runtime.CalendarDate.parts(runtime.CalendarDate.toRome(env.GetServerTime()))
        return { year = year, month = month }
    end,
    GetNumDayEvents = function()
        return 1
    end,
    GetDayEvent = function()
        return { title = "Festa del calendario", startTime = { hour = 20, minute = 30 } }
    end,
}
local function shownText(text)
    for _, widget in ipairs(widgets) do
        if widget.text == text and shown(widget) then
            return widget
        end
    end
end
-- The game-events legend chip toggles the client calendar in the day panel.
local gameCalendar = assert(activeControl(runtime.L.calendarGameEvents))
gameCalendar.scripts.OnClick(gameCalendar)
assert(shownText("Festa del calendario"))
assert(shownText("20:30"))
gameCalendar.scripts.OnClick(gameCalendar)
assert(not shownText("Festa del calendario"))
do
    local function expectAgenda(status)
        assert(shownText(status))
    end
    env.C_Calendar.GetNumDayEvents = function()
        return 0
    end
    gameCalendar.scripts.OnClick(gameCalendar)
    expectAgenda(runtime.L.calendarEmpty)
    gameCalendar.scripts.OnClick(gameCalendar)
    env.C_Calendar.GetNumDayEvents = function() end
    gameCalendar.scripts.OnClick(gameCalendar)
    expectAgenda(runtime.L.calendarGameUnavailable)
    gameCalendar.scripts.OnClick(gameCalendar)
end
local newEvent = assert(findControl(runtime.L.calendarNew))
assert(newEvent.visible)
newEvent.scripts.OnClick(newEvent)
local titleField, durationField
for index, widget in ipairs(widgets) do
    if widget.text == runtime.L.calendarTitle then
        titleField = widgets[index + 1]
    elseif widget.text == runtime.L.calendarDurationForm then
        durationField = widgets[index + 1]
    end
end
for _, widget in ipairs(widgets) do
    if widget.title and widget.title.text == runtime.L.calendarMore then
        widget.scripts.OnClick(widget)
    end
end
do
    -- A repeating event previews its dates as chips; "Mai" hides them.
    local function previewChips()
        local count = 0
        for _, widget in ipairs(widgets) do
            if
                type(widget.text) == "string"
                and widget.text:find("^%a%a%a %d+ %a%a%a")
                and not widget.scripts.OnClick
                and widget.parent
                and widget.parent.kind == "Frame"
                and widget.parent.parent
                and widget.parent.parent.kind == "Frame"
                and shown(widget)
            then
                count = count + 1
            end
        end
        return count
    end
    equal(previewChips(), 0)
    local weekly = assert(activeControl(runtime.L.calendarPatterns.weekly))
    weekly.scripts.OnClick(weekly)
    equal(previewChips(), 4)
    local fewer = assert(activeControl("-"))
    fewer.scripts.OnClick(fewer)
    equal(previewChips(), 3)
    local never = assert(activeControl(runtime.L.calendarPatternNever))
    never.scripts.OnClick(never)
    equal(previewChips(), 0)
end
assert(titleField and titleField.kind == "EditBox")
titleField:SetText("Evento di prova")
assert(durationField and durationField.kind == "EditBox")
durationField:SetText("1")
local saveEvent = assert(activeControl(runtime.L.calendarSave))
saveEvent.scripts.OnClick(saveEvent)
local savedEvent = false
for _, widget in ipairs(widgets) do
    savedEvent = savedEvent or widget.text == runtime.L.calendarSaved
end
assert(savedEvent)
local signup = assert(findControl(runtime.L.calendarAnswers.C))
signup.scripts.OnClick(signup)
local signedUp = false
for _, widget in ipairs(widgets) do
    signedUp = signedUp or widget.text == runtime.L.calendarResponseSaved
end
assert(signedUp)
do
    -- Offline changes appear in a box on the calendar page, never as a notice.
    local original, service = runtime.Calendar.offlineChanges, nil
    runtime.Calendar.offlineChanges = function(calendar)
        runtime.Calendar.offlineChanges, service = original, calendar
        for _, row in ipairs(calendar:list(0, 4294967295)) do
            calendar:collectOffline(row.key, row.record.current)
        end
        return original(calendar)
    end
    local back = assert(activeControl(runtime.L.calendarBack))
    back.scripts.OnClick(back)
    local title
    for _, widget in ipairs(widgets) do
        if widget.text == runtime.L.calendarOfflineOne and shown(widget) then
            title = widget
        end
    end
    assert(title)
    local entry
    for _, widget in ipairs(widgets) do
        if
            type(widget.text) == "string"
            and widget.text:find("· Evento di prova$")
            and widget.scripts.OnClick
            and shown(widget)
        then
            entry = widget
        end
    end
    assert(entry)
    entry.scripts.OnClick(entry)
    -- Opening the event from the box removes it; the detail screen is back.
    assert(activeControl(runtime.L.calendarAnswers.U))
    assert(not shown(title))
    equal(#service:offlineChanges(), 0)
end
local groupsTab = assert(mainUi.tabs.groups)
do
    groupsTab.scripts.OnClick(groupsTab)
    equal(runtime.L.signalKinds.questing, "Missioni in gruppo")
    equal(runtime.L.signalKinds.help, "Aiuto per missioni")
    equal(runtime.L.signalKinds.battleground, "Campi di battaglia")
    equal(runtime.L.signalKinds.world, nil)
    local newGroup = assert(activeControl(runtime.L.signalNew))
    local missionsFilter = assert(activeControl(runtime.L.signalKinds.questing))
    missionsFilter.scripts.OnClick(missionsFilter)
    assert(missionsFilter.selected)
    newGroup.scripts.OnClick(newGroup)
    local questingSubmit = assert(mainUi.groups.publishButton)
    assert(questingSubmit:IsVisible() and questingSubmit.text == runtime.L.signalPublish.questing)
    equal(questingSubmit.kind, "primary")
    equal(questingSubmit:GetHeight(), runtime.Theme.sizes.button)
    local dungeonForm = assert(activeControl(runtime.L.signalKinds.dungeon))
    local function groupCheckbox(caption)
        for _, widget in ipairs(widgets) do
            if
                widget.text == caption
                and widget.parent
                and widget.parent.kind == "CheckButton"
                and shown(widget)
            then
                return widget.parent
            end
        end
    end
    env.UnitLevel = function()
        return 24
    end
    env.C_LFGList = {
        GetAvailableActivityGroups = function(category)
            return category == 2 and { 402 } or {}
        end,
        GetAvailableActivities = function(category, group)
            return category == 2 and group == 402 and { 77, 78, 79, 80, 81, 82, 83, 84 } or {}
        end,
        GetActivityInfoTable = function(id)
            local ranges = {
                [77] = { "Caverne dei Lamenti", 15, 25 },
                [78] = { "Abissi Neri", 10, 18 },
                [79] = { "Fortezza", 40, 50 },
                [80] = { "Riserva", 45, 50 },
                [81] = { "Santuario", 46, 50 },
                [82] = { "Torre", 47, 50 },
                [83] = { "Valle", 48, 50 },
                [84] = { "Ziggurat", 49, 50 },
            }
            local entry = ranges[id]
            if entry then
                return {
                    fullName = entry[1] .. " (normale)",
                    shortName = entry[1],
                    categoryID = 2,
                    minLevel = 0,
                    minLevelSuggestion = entry[2],
                    maxLevelSuggestion = entry[3],
                }
            end
        end,
    }
    dungeonForm.scripts.OnClick(dungeonForm)
    assert(dungeonForm.selected)
    local function visibleActivities()
        local rows = {}
        for _, widget in ipairs(frames) do
            if widget.activity and shown(widget) then
                rows[widget.activity.id] = widget
            end
        end
        return rows
    end
    local available = visibleActivities()
    assert(available[77] and not available[78] and not available[79])
    equal(available[77].label.text, "Caverne dei Lamenti")
    equal(available[77].range.text, "Livelli 15–25")
    local allDungeons = assert(groupCheckbox(runtime.L.signalDungeonAllLevels))
    allDungeons:SetChecked(true)
    allDungeons.scripts.OnClick(allDungeons)
    available = visibleActivities()
    assert(available[78] and available[79])
    local dungeonScroll = available[77].parent.parent
    dungeonScroll:SetVerticalScroll(runtime.DungeonDraftView.rowHeight * 5)
    available = visibleActivities()
    assert(available[84] and not available[77])
    dungeonScroll:SetVerticalScroll(0)
    available = visibleActivities()
    do
        local quest = env.C_QuestLog or {}
        env.C_QuestLog = quest
        local journal = {
            { title = "Mulgore", isHeader = true },
            { title = "La caccia comincia", questID = 33, difficultyLevel = 23 },
            { title = "Caverne dei Lamenti", isHeader = true },
            { title = "Il sentiero dei Druidi", questID = 34 },
            { title = "Nel cuore delle caverne", questID = 35 },
            { title = "Fortezza", isHeader = true },
            { title = "Dentro le mura", questID = 36 },
        }
        quest.GetNumQuestLogEntries = function()
            return #journal
        end
        quest.GetInfo = function(index)
            return journal[index]
        end
        quest.IsOnQuest = function(id)
            return id >= 33 and id <= 36
        end
        quest.GetTitleForQuestID = function(id)
            return id == 33 and "La caccia comincia" or nil
        end
    end
    available[79].scripts.OnClick(available[79])
    assert(available[79].mark.visible)
    assert(activeControl(runtime.L.signalQuestCount:format(1)))
    allDungeons:SetChecked(false)
    allDungeons.scripts.OnClick(allDungeons)
    available = visibleActivities()
    assert(available[77] and not available[79] and not available[77].mark.visible)
    assert(activeControl(runtime.L.signalChooseQuest))
    available[77].scripts.OnClick(available[77])
    assert(available[77].mark.visible)
    assert(not activeControl(runtime.L.pickerSearch))
    local chooseQuest = assert(activeControl(runtime.L.signalQuestCount:format(2)))
    chooseQuest.scripts.OnClick(chooseQuest)
    -- Only the quests of the dungeon are listed, already ticked.
    local choice = mainUi.groups.questChoice
    local druids = assert(activeControl("Il sentiero dei Druidi"))
    assert(druids.box.mark.visible)
    assert(not activeControl("La caccia comincia"))
    druids.scripts.OnClick(druids)
    assert(not druids.box.mark.visible)
    local questsDone = assert(activeControl(runtime.L.groupQuestsDone))
    questsDone.scripts.OnClick(questsDone)
    assert(not choice.pane.visible)
    equal(chooseQuest.text, runtime.L.signalQuestCount:format(1))
    available[77].scripts.OnClick(available[77])
    equal(chooseQuest.text, runtime.L.signalQuestCount:format(1))
    chooseQuest.scripts.OnClick(chooseQuest)
    -- The rest of the journal answers to a search, and a pick stays in sight.
    choice.search:SetText("caccia")
    choice:refresh()
    assert(not activeControl("Il sentiero dei Druidi"))
    local hunt = assert(activeControl("La caccia comincia"))
    hunt.scripts.OnClick(hunt)
    choice.search:SetText("")
    choice:refresh()
    assert(activeControl("La caccia comincia") and activeControl("Il sentiero dei Druidi"))
    questsDone.scripts.OnClick(questsDone)
    equal(chooseQuest.text, runtime.L.signalQuestCount:format(2))
    local healerRole = assert(activeControl(runtime.L.calendarRoles.H))
    equal(healerRole.icon.atlas, "groupfinder-icon-role-large-heal")
    local damageRole = assert(activeControl(runtime.L.calendarRoles.D))
    -- The build already says healer; more roles can be offered.
    assert(healerRole.mark.visible and not damageRole.mark.visible)
    damageRole.scripts.OnClick(damageRole)
    assert(healerRole.mark.visible and damageRole.mark.visible)
    damageRole.scripts.OnClick(damageRole)
    assert(healerRole.mark.visible and not damageRole.mark.visible)
    -- A level 24 character gains experience there: the goal is already on.
    local xp = assert(groupCheckbox(runtime.L.signalXp))
    equal(xp:GetChecked(), true)
    local saveGroup = questingSubmit
    assert(saveGroup:IsVisible() and saveGroup.text == runtime.L.signalPublish.dungeon)
    equal(saveGroup.point[1], "BOTTOMRIGHT")
    assert(saveGroup:GetHeight() > newGroup:GetHeight())
    saveGroup.scripts.OnClick(saveGroup)
    assert(activeControl(runtime.L.signalWithdraw))
    for _, guild in pairs(env.ViperiumDB.guilds) do
        for _, signal in pairs(guild.signals) do
            equal(signal.activity, 77)
            equal(signal.minimum, 15)
            equal(table.concat(signal.quests, ","), "33,35")
            equal(signal.roles, 2)
            equal(signal.xp, true)
            equal(signal.start, 0)
        end
    end
    local groupBack = assert(activeControl(runtime.L.calendarBack))
    groupBack.scripts.OnClick(groupBack)
    local allGroups = assert(activeControl(runtime.L.signalAll))
    allGroups.scripts.OnClick(allGroups)
    -- The kinds of the searches on the board, in the order of the table.
    local function boardSections()
        local present, sections = {}, {}
        for _, entry in ipairs(mainUi.groups.table.entries) do
            local kind = entry.row and runtime.SignalModel.category(entry.row)
            if kind and not present[kind] then
                present[kind] = true
                sections[#sections + 1] = runtime.L.signalKinds[kind]
            end
        end
        return table.concat(sections, ",")
    end
    equal(boardSections(), runtime.L.signalKinds.dungeon)
    newGroup.scripts.OnClick(newGroup)
    local battlegroundForm = assert(activeControl(runtime.L.signalKinds.battleground))
    battlegroundForm.scripts.OnClick(battlegroundForm)
    local function stageControl(name)
        for _, widget in ipairs(frames) do
            if
                widget.label
                and widget.label.text == name
                and widget.range
                and widget.mark
                and shown(widget)
            then
                return widget
            end
        end
    end
    local eligible = assert(stageControl(runtime.L.signalPvpActivities[runtime.SignalModel.pvp.arathi]))
    local unavailable = assert(stageControl(runtime.L.signalPvpActivities[runtime.SignalModel.pvp.alterac]))
    assert(eligible.enabled and not unavailable.enabled)
    equal(eligible.range.text, "Livelli 20–29")
    equal(unavailable.range.text, "Dal livello 51")
    eligible.scripts.OnClick(eligible)
    assert(eligible.mark.visible and not unavailable.mark.visible)
    saveGroup.scripts.OnClick(saveGroup)
    assert(activeControl(runtime.L.signalWithdraw))
    groupBack.scripts.OnClick(groupBack)
    equal(boardSections(), runtime.L.signalKinds.dungeon .. "," .. runtime.L.signalKinds.battleground)

    newGroup.scripts.OnClick(newGroup)
    battlegroundForm.scripts.OnClick(battlegroundForm)
    eligible.scripts.OnClick(eligible)
    local plan = assert(groupCheckbox(runtime.L.signalSchedule))
    plan:SetChecked(true)
    plan.scripts.OnClick(plan)
    local civil = runtime.CalendarDate.toRome(env.GetServerTime())
    local dateControl =
        assert(activeControl(runtime.CalendarWords.shortDate(runtime.CalendarDate.midnight(civil))))
    dateControl.scripts.OnClick(dateControl)
    local calendarToday = assert(activeControl(runtime.L.dateToday))
    local tomorrow = runtime.CalendarDate.midnight(civil) + runtime.CalendarDate.day
    local calendarDay = calendarToday.parent
    local selected
    for _, widget in ipairs(frames) do
        if widget.day == tomorrow and widget.parent == calendarDay and shown(widget) then
            widget.scripts.OnClick(widget)
            selected = true
            break
        end
    end
    assert(selected)
    equal(dateControl:GetText(), runtime.CalendarWords.shortDate(tomorrow))
    local hourSelector
    for _, widget in ipairs(frames) do
        if
            widget.kind == "DropdownButton"
            and widget.parent == dateControl.parent
            and widget.point[2] == 127
            and shown(widget)
        then
            hourSelector = widget
            break
        end
    end
    assert(hourSelector)
    hourSelector.menuGenerator(hourSelector, {
        SetScrollMode = function() end,
        CreateRadio = function(_, _, _, selectHour, hour)
            if hour == 21 then
                selectHour(hour)
            end
        end,
    })
    equal(hourSelector:GetText(), "21")
    saveGroup.scripts.OnClick(saveGroup)
    assert(activeControl(runtime.L.signalWithdraw))
    groupBack.scripts.OnClick(groupBack)
    equal(boardSections(), runtime.L.signalKinds.dungeon .. "," .. runtime.L.signalKinds.battleground)
    local battlegroundFilter = assert(activeControl(runtime.L.signalKinds.battleground))
    battlegroundFilter.scripts.OnClick(battlegroundFilter)
    equal(boardSections(), runtime.L.signalKinds.battleground)
    local scheduled = 0
    for _, control in ipairs(mainUi.groups.table.rows) do
        local signal = shown(control) and control.entry and control.entry.row
        if signal then
            equal(signal.activity, runtime.SignalModel.pvp.arathi)
            if signal.start > 0 then
                assert(control.cells.state.text:find("Parte ", 1, true))
                equal(select(4, runtime.CalendarDate.parts(runtime.CalendarDate.toRome(signal.start))), 21)
                scheduled = scheduled + 1
            end
        end
    end
    equal(scheduled, 1)
    allGroups.scripts.OnClick(allGroups)
    for _ = 1, 4 do
        world.now = world.now + 1
        newGroup.scripts.OnClick(newGroup)
        battlegroundForm.scripts.OnClick(battlegroundForm)
        eligible.scripts.OnClick(eligible)
        saveGroup.scripts.OnClick(saveGroup)
        groupBack.scripts.OnClick(groupBack)
    end
    membersWindow:SetSize(724, 542)
    tick()
    -- Searching shows its own minimap button and window; hiding the window
    -- never stops the search.
    do
        local hud = mainUi.groupHud
        assert(#hud.states > 1 and hud.minimap.visible and hud.card.visible)
        hud.minimap.scripts.OnClick(hud.minimap, "LeftButton")
        assert(not hud.card.visible and hud.minimap.visible)
        hud.minimap.scripts.OnClick(hud.minimap, "LeftButton")
        assert(hud.card.visible)
        local before, key = #hud.states, hud.key
        hud.card.stop.scripts.OnClick(hud.card.stop)
        equal(#hud.states, before - 1)
        assert(hud.key ~= key)
    end
    -- The dungeon leads the table on a narrow page too.
    assert(boardSections():find(runtime.L.signalKinds.dungeon, 1, true) == 1)
    membersWindow:SetSize(savedWidth, savedHeight)
    tick()
    newGroup.scripts.OnClick(newGroup)
    local helpForm = assert(activeControl(runtime.L.signalKinds.help))
    helpForm.scripts.OnClick(helpForm)
    local helpQuest = assert(activeControl(runtime.L.signalChooseHelp))
    helpQuest.scripts.OnClick(helpQuest)
    local questRow = assert(activeControl("La caccia comincia"))
    questRow.scripts.OnClick(questRow)
    for _, widget in ipairs(frames) do
        assert(widget.kind ~= "EditBox" or widget.parent ~= helpQuest.parent or not shown(widget))
    end
    local submitHelp = assert(activeControl(runtime.L.signalPublish.help))
    submitHelp.scripts.OnClick(submitHelp)
    local foundHelp = false
    for _, guild in pairs(env.ViperiumDB.guilds) do
        for _, signal in pairs(guild.signals) do
            if signal.kind == "help" then
                equal(signal.minimum, 23)
                foundHelp = true
            end
        end
    end
    assert(foundHelp)
end
local competitionsTab = assert(mainUi.tabs.competitions)
competitionsTab.scripts.OnClick(competitionsTab)
-- Opening a page builds its board; the other screens wait to be needed.
assert(mainUi.competitions.board and not mainUi.competitions.form and not mainUi.competitions.history)
env.C_Map = {
    GetBestMapForUnit = function()
        return 42
    end,
    GetMapInfo = function(zone)
        local names = { [41] = "Mulgore", [42] = "Durotar" }
        return names[zone] and { name = names[zone] } or nil
    end,
    GetMapChildrenInfo = function()
        return { { mapID = 41, name = "Mulgore" } }
    end,
}
local newCompetition = assert(findControl(runtime.L.competitionNew))
newCompetition.scripts.OnClick(newCompetition)
local competitionTitle, lootSearch, lootPoints
for index, widget in ipairs(widgets) do
    if widget.text == runtime.L.calendarTitle then
        competitionTitle = widgets[index + 1]
    end
end
assert(competitionTitle)
competitionTitle:SetText("Gara di prova")
local zone = assert(activeControl("Durotar"))
zone.scripts.OnClick(zone)
pickName("mulg", "Mulgore")
local lootNames = { [6289] = "Pesce di prova", [77] = "Oggetto di prova" }
env.C_Item = {
    GetItemNameByID = function(id)
        return lootNames[id]
    end,
    GetItemIDForItemInfo = function(name)
        return name == "Oggetto di prova" and 77 or nil
    end,
    RequestLoadItemDataByID = function() end,
}
-- The fixture's Mulgore holds the fish of the real one.
runtime.FishingData.zones[41] = runtime.FishingData.zones[1412]
local picker = assert(findControl(runtime.L.lootRules))
picker.scripts.OnClick(picker)
do
    lootNames[6291] = "Pesciolino di prova"
    fire("GET_ITEM_INFO_RECEIVED", 6291, true)
    tick()
    local function pointsOf(id)
        for _, widget in ipairs(frames) do
            if widget.id == id and widget.points and widget.special and shown(widget) then
                return widget.points
            end
        end
    end
    local function assign(id, points)
        local input = assert(pointsOf(id), id)
        input:SetText(points)
        input.scripts.OnTextChanged(input, true)
    end
    assert(shownText("Pesciolino di prova") and shownText("Pesce di prova"))
    assert(
        shownText(
            runtime.L.fishingSources.forever:gsub("{catches}", "4.315")
                .. " · "
                .. runtime.L.fishingSkill:format(25)
        )
    )
    local suggest = assert(activeControl(runtime.L.fishingSuggest))
    suggest.scripts.OnClick(suggest)
    equal(pointsOf(6291):GetText(), "1")
    equal(pointsOf(6289):GetText(), "2")
    equal(pointsOf(6295):GetText(), "150")
    assert(shownText("In 30 minuti: circa 80 catture e 111 punti a testa"))
    -- Potions stay in their closed group and score nothing.
    equal(pointsOf(118), nil)
    for _, id in ipairs({ 6292, 6294, 6295, 6643 }) do
        assign(id, "")
    end
    assign(6291, "7")
    assign(6289, "2000")
    assert(shownText(runtime.L.lootPointsInvalid))
    assign(6289, "3")
    assert(not shownText(runtime.L.lootPointsInvalid))
    local usePicker = assert(activeControl(runtime.L.fishingAdd))
    usePicker.scripts.OnClick(usePicker)
    pickName("Oggetto di prova")
    equal(pointsOf(77):GetText(), "1")
    assign(77, "0")
end
local lootBack = assert(activeControl(runtime.L.calendarBack))
lootBack.scripts.OnClick(lootBack)
equal(competitionTitle:GetText(), "Gara di prova")
local function prizeInput(place)
    for _, widget in ipairs(frames) do
        if widget.place == place and widget.kind == "EditBox" and shown(widget) then
            return widget
        end
    end
end
assert(shownText(runtime.L.scagliePrizes))
assert(prizeInput(1)):SetText("100")
assert(prizeInput(3)):SetText("25")
-- A hidden competition keeps its Scaglie prizes; a short hint says the
-- standings are revealed when the race is sealed.
local hiddenChoice = assert(activeControl(runtime.L.competitionHidden))
hiddenChoice.scripts.OnClick(hiddenChoice)
assert(shownText(runtime.L.competitionHiddenHint))
equal(assert(prizeInput(1)):GetText(), "100")
local publicChoice = assert(activeControl(runtime.L.competitionPublic))
publicChoice.scripts.OnClick(publicChoice)
assert(not shownText(runtime.L.competitionHiddenHint))
local publishCompetition = assert(findControl(runtime.L.competitionPublish))
assert(publishCompetition.parent.visible)
publishCompetition.scripts.OnClick(publishCompetition)
local savedCompetition = false
for _, widget in ipairs(widgets) do
    savedCompetition = savedCompetition or widget.text == runtime.L.competitionSaved
end
assert(savedCompetition)
local function checkFishingRules()
    for _, guild in pairs(env.ViperiumDB.guilds) do
        for _, record in pairs(guild.competitions or {}) do
            if record.event.title == "Gara di prova" then
                equal(record.event.zone, 41)
                equal(#record.event.rules, 2)
                equal(runtime.CompetitionModel.rule(record.event, 6291), 7)
                equal(runtime.CompetitionModel.rule(record.event, 6289), 3)
                equal(record.event.prizes[1], 100)
                equal(record.event.prizes[2], 0)
                equal(record.event.prizes[3], 25)
                return
            end
        end
    end
    error("Expected the configured fishing competition")
end
checkFishingRules()
-- An entry of "Gestisci la gara".
local function manageRace(caption)
    local menu, run = mainUi.competitions.manage, nil
    assert(shown(menu))
    menu.menuGenerator(menu, {
        CreateButton = function(_, text, callback)
            run = text == caption and callback or run
        end,
    })
    assert(run, caption)()
end
manageRace(runtime.L.competitionDuplicate)
-- The kinds are pictures over the form.
local function kindTile(index)
    local tiles = mainUi.competitions.kindTiles
    return shown(tiles) and tiles.buttons[index].control or nil
end
local kind = assert(kindTile(2))
kind.scripts.OnClick(kind)
competitionTitle:SetText("Raccolta di prova")
lootNames[2770] = "Minerale di prova"
lootNames[769] = "Carne di cinghiale di prova"
local drops = assert(findControl(runtime.L.competitionDropsOff))
assert(drops.visible)
drops.scripts.OnClick(drops)
equal(drops:GetText(), runtime.L.competitionDropsOn)
picker.scripts.OnClick(picker)
-- The page of the points is built the first time it opens.
for index, widget in ipairs(widgets) do
    if widget.text == runtime.L.lootSearch then
        lootSearch = widgets[index + 1]
    elseif widget.text == runtime.L.lootPoints then
        lootPoints = widgets[index + 1]
    end
end
assert(lootSearch and lootPoints)
local applyPoints = assert(findControl(runtime.L.lootApply))
lootSearch:SetText("minerale")
lootSearch.scripts.OnTextChanged(lootSearch)
tick()
local material = assert(findControl("Minerale di prova · Suggerito"))
material.scripts.OnClick(material)
lootPoints:SetText("4")
applyPoints.scripts.OnClick(applyPoints)
lootSearch:SetText("cinghiale")
lootSearch.scripts.OnTextChanged(lootSearch)
tick()
local meat = assert(findControl("Carne di cinghiale di prova · Suggerito"))
meat.scripts.OnClick(meat)
lootPoints:SetText("2")
applyPoints.scripts.OnClick(applyPoints)
lootBack.scripts.OnClick(lootBack)
publishCompetition.scripts.OnClick(publishCompetition)
local gatheringRules
for _, guild in pairs(env.ViperiumDB.guilds) do
    for _, record in pairs(guild.competitions or {}) do
        if record.event.title == "Raccolta di prova" then
            equal(record.event.kind, 2)
            equal(record.event.creatureDrops, true)
            gatheringRules = record.event.rules
        end
    end
end
equal(#gatheringRules, 2)
equal(gatheringRules[1].id, 2770)
equal(gatheringRules[1].points, 4)
equal(gatheringRules[2].id, 769)
equal(gatheringRules[2].points, 2)
checkFishingRules()
local joinCompetition = assert(activeControl(runtime.L.competitionJoin))
joinCompetition.scripts.OnClick(joinCompetition)
do
    local leave = assert(activeControl(runtime.L.competitionLeave))
    leave.scripts.OnClick(leave)
    equal(activeControl(runtime.L.competitionLeave), nil)
    joinCompetition = assert(activeControl(runtime.L.competitionJoin))
    joinCompetition.scripts.OnClick(joinCompetition)
    assert(activeControl(runtime.L.competitionLeave))
    manageRace(runtime.L.competitionEdit)
    equal(kindTile(2), nil)
    competitionTitle:SetText("Raccolta modificata")
    local save = assert(activeControl(runtime.L.competitionSaveEdit))
    save.scripts.OnClick(save)
    local edited
    for _, guild in pairs(env.ViperiumDB.guilds) do
        for _, record in pairs(guild.competitions or {}) do
            if record.event.title == "Raccolta modificata" then
                edited = record.event
            end
        end
    end
    equal(assert(edited).revision, 1)
    equal(edited.kind, 2)
    -- A hidden race shows the "Nascosta" chip until it is sealed.
    assert(not shownText(runtime.L.competitionHidden))
    edited.hidden = true
    mainUi:refresh()
    assert(shownText(runtime.L.competitionHidden))
    edited.hidden = false
    mainUi:refresh()
    assert(not shownText(runtime.L.competitionHidden))
    assert(activeControl(runtime.L.competitionJoin) == nil)
    assert(activeControl(runtime.L.competitionLeave))
    -- A result by hand needs a race that has begun.
    equal(activeControl(runtime.L.competitionRecord), nil)
    local start = edited.start
    edited.start = env.GetServerTime() - 60
    mainUi:refresh()
    local recordScore = assert(activeControl(runtime.L.competitionRecord))
    recordScore.scripts.OnClick(recordScore)
    local nowChoice = assert(activeControl(runtime.L.competitionUseNow))
    nowChoice.scripts.OnClick(nowChoice)
    assert(
        activeControl(
            runtime.CalendarWords.shortDate(
                runtime.CalendarDate.midnight(runtime.CalendarDate.toRome(env.GetServerTime()))
            )
        )
    )
    local restoreNow = assert(activeControl(runtime.L.dateNow))
    restoreNow.scripts.OnClick(restoreNow)
    assert(activeControl(runtime.L.competitionUseNow))
    local scoreBack = assert(activeControl(runtime.L.calendarBack))
    scoreBack.scripts.OnClick(scoreBack)
    edited.start = start
    mainUi:refresh()
end
do
    -- A battleground competition covers every battleground or one: the zone
    -- button cycles through the choices and the Honor rule is preselected.
    manageRace(runtime.L.competitionDuplicate)
    local kindButton = assert(kindTile(6))
    kindButton.scripts.OnClick(kindButton)
    assert(activeControl(runtime.L.competitionAnyBattleground))
    local scope = assert(activeControl(runtime.L.competitionBattlegrounds[489]))
    scope.scripts.OnClick(scope)
    competitionTitle:SetText("Onore di prova")
    local publish = assert(activeControl(runtime.L.competitionPublish))
    publish.scripts.OnClick(publish)
    local battleground
    for _, guild in pairs(env.ViperiumDB.guilds) do
        for _, record in pairs(guild.competitions or {}) do
            if record.event.title == "Onore di prova" then
                battleground = record.event
            end
        end
    end
    equal(assert(battleground).kind, runtime.CompetitionModel.battleground)
    equal(battleground.zone, 489)
    -- The detail names the chosen battleground.
    local named = false
    for _, widget in ipairs(widgets) do
        local text = shown(widget) and type(widget.text) == "string" and widget.text or ""
        named = named or text:find(runtime.L.competitionBattlegrounds[489], 1, true) ~= nil
    end
    assert(named)
    equal(#battleground.rules, 1)
    equal(battleground.rules[1].id, 1)
    -- The guild's rule is the default: the best of three battlegrounds.
    equal(battleground.matches, 3)
    equal(battleground.scoring, runtime.CompetitionModel.scoring.best)
end
local finishedBy = 0
for _, guild in pairs(env.ViperiumDB.guilds) do
    for _, record in pairs(guild.competitions or {}) do
        finishedBy = math.max(finishedBy, runtime.CompetitionModel.finish(record.event))
    end
end
world.now = world.now + finishedBy - env.GetServerTime() + 1
tick()
-- A competition shows as a card with its title over the picture.
local function includesRow(name)
    for _, card in ipairs(mainUi.competitions.cards) do
        if shown(card) and card.title.text == name then
            return true
        end
    end
    return false
end
-- A race that is over stays until it is closed; one with nobody leaves.
assert(includesRow("Raccolta modificata"))
assert(not includesRow("Gara di prova"))
local history = assert(findControl(runtime.L.competitionHistory))
history.scripts.OnClick(history)
local historyPane
for _, widget in ipairs(widgets) do
    -- The heading also names the guild points (2.31 line).
    local empty = runtime.L.competitionHistoryEmpty
    if type(widget.text) == "string" and widget.text:sub(1, #empty) == empty then
        historyPane = widget.parent
    end
end
assert(historyPane)
local historyBack = assert(activeControl(runtime.L.calendarBack))
historyBack.scripts.OnClick(historyBack)
local tournamentsTab = assert(findControl(runtime.L.tournaments))
equal(tournamentsTab.parent, competitionsTab.parent)
assert(tournamentsTab.visible and competitionsTab.visible)
tournamentsTab.scripts.OnClick(tournamentsTab)
equal(tournamentsTab.enabled, false)
equal(competitionsTab.enabled, true)
assert(not history.parent.parent.visible)
local newTournament = assert(activeControl(runtime.L.tournamentNew))
newTournament.scripts.OnClick(newTournament)
local titleInput
for _, widget in ipairs(frames) do
    if widget.caption and widget.caption.text == runtime.L.tournamentName then
        titleInput = widget
    end
end
local tournamentSave = assert(activeControl(runtime.L.tournamentCreate))
assert(titleInput)
assert(activeControl(runtime.L.calendarDiscard))
local tournamentToday = runtime.CalendarWords.shortDate(
    runtime.CalendarDate.midnight(runtime.CalendarDate.toRome(env.GetServerTime()))
)
assert(activeControl(tournamentToday))
titleInput:SetText("Torneo di collaudo")
assert(shownText(runtime.L.scagliePrizePanel))
assert(prizeInput(1)):SetText("300")
tournamentSave.scripts.OnClick(tournamentSave)
-- The banner lists the prizes and the standings get a Scaglie column.
do
    local prizeLine
    for _, widget in ipairs(widgets) do
        if type(widget.text) == "string" and widget.text:find("1°|r 300", 1, true) and shown(widget) then
            prizeLine = widget
        end
    end
    assert(prizeLine)
    assert(shownText(runtime.L.scaglie))
end
-- The board: banner with title and chips, stages and standings panels.
assert(shownText(runtime.L.tournamentKicker))
assert(shownText("Torneo di collaudo"))
assert(shownText(runtime.L.tournamentStagesDone:format(0, 0)))
-- Another member who manages it moves its dates: the open page follows.
do
    local page = mainUi.tournaments
    local header = page:record().header
    local finish = header.finish
    header.finish, page.lastDraw = finish + 86400, nil
    page:refresh()
    equal(page.finish, finish + 86400)
    header.finish, page.lastDraw = finish, nil
    page:refresh()
    equal(page.finish, finish)
end
assert(shownText(runtime.L.tournamentStages))
assert(shownText(runtime.L.tournamentStandings))
local manualStage = assert(activeControl(runtime.L.tournamentManual))
manualStage.scripts.OnClick(manualStage)
titleInput:SetText("Pesca verificata")
equal(tournamentSave.text, runtime.L.tournamentSave)
tournamentSave.scripts.OnClick(tournamentSave)
local enterPoints = assert(activeControl(runtime.L.tournamentEnterPoints))
enterPoints.scripts.OnClick(enterPoints)
local scoreEntry
for _, widget in ipairs(frames) do
    if widget.kind == "EditBox" and widget.parent and widget.parent.kind == "ScrollFrame" then
        scoreEntry = widget
    end
end
assert(scoreEntry)
scoreEntry:SetText(player.name .. " = 18")
tournamentSave.scripts.OnClick(tournamentSave)
-- A stage of a new tournament gives points by place: 10 to the first.
local stageScore = assert(shownText("+10"))
assert(shownText(runtime.L.tournamentRacePoints:format(18)))
local countDouble = assert(activeControl(runtime.L.tournamentCountDouble))
countDouble.scripts.OnClick(countDouble)
assert(shownText("+20"))
assert(activeControl(runtime.L.tournamentCountNormal))
assert(shownText(runtime.L.tournamentChipProvisional))
local confirmStage = assert(activeControl(runtime.L.tournamentConfirmStage))
confirmStage.scripts.OnClick(confirmStage)
assert(shownText(runtime.L.tournamentChipConfirmed))
assert(activeControl(runtime.L.calendarBack)).scripts.OnClick(assert(activeControl(runtime.L.calendarBack)))
-- Back on the board: the confirmed stage and the member's total.
assert(shownText("Pesca verificata"))
assert(shownText(runtime.L.tournamentStagesDoneOne:format(1, 1)))
assert(shownText(runtime.L.tournamentStageColumn:format(1) .. runtime.L.tournamentDoubleMark))
assert(shownText("20"))
competitionsTab.scripts.OnClick(competitionsTab)
assert(history.parent.parent.visible)
assert(not shown(stageScore) and not shownText("Pesca verificata"))
tournamentsTab.scripts.OnClick(tournamentsTab)
assert(shownText("Pesca verificata"))
local overview = assert(findControl(runtime.L.overview))
overview.scripts.OnClick(overview)
equal(env.ViperiumDB["local"].dashboard, nil)
local discovery = assert(findControl(runtime.L.discover))
assert(not discovery.visible)
local settingsShortcut
for _, widget in ipairs(widgets) do
    if widget.tooltip == runtime.L.navigationNames.tools and shown(widget) then
        settingsShortcut = widget
        break
    end
end
assert(settingsShortcut).scripts.OnClick(settingsShortcut)
-- Opzioni › Guide da seguire opens the choice of the guides over Panoramica.
local customize = assert(activeControl(runtime.L.optionsHomeCustomize))
customize.scripts.OnClick(customize)
equal(mainUi.page, "overview")
do
    -- The footer says when the guild was last heard.
    local sync = mainUi.core.sync
    local heardAt = sync.heardAt
    for seconds, text in pairs({
        [59] = runtime.L.shellSyncedNow,
        [60] = runtime.L.shellSyncedMinute,
        [3599] = runtime.L.shellSyncedMinutes:format(59),
        [3600] = runtime.L.shellSyncedHour,
        [7200] = runtime.L.shellSyncedHours:format(2),
    }) do
        sync.heardAt = mainUi.core.platform:time() - seconds
        mainUi:refreshChrome(mainUi.dashboard)
        equal(mainUi.footerSync.text, text)
    end
    sync.heardAt = heardAt
end
local homeSettings = assert(mainUi.dashboard.settings)
assert(homeSettings.shade:IsShown())
homeSettings.done.scripts.OnClick(homeSettings.done)
assert(not homeSettings.shade:IsShown())
do
    local journal = env.C_QuestLog
    local entries = {
        { title = "Caverne dei Lamenti", isHeader = true },
        { title = "Missione per il collaudo", questID = 101 },
    }
    env.C_QuestLog = {
        GetNumQuestLogEntries = function()
            return #entries
        end,
        GetInfo = function(index)
            return entries[index]
        end,
        IsOnQuest = function(id)
            return id == 101
        end,
        IsQuestFlaggedCompleted = function()
            return false
        end,
    }
    env.C_QuestLine = {
        GetAvailableQuestLines = function()
            return {
                {
                    questID = 102,
                    questName = "Missione da prendere",
                    isQuestStart = true,
                    isHidden = false,
                    inProgress = false,
                },
            }
        end,
    }
    local opened, mapOpened
    local originalMapAction = env.C_Map.OpenWorldMap
    env.C_Map.OpenWorldMap = function(id)
        mapOpened = id
    end
    env.QuestMapFrame_OpenToQuestDetails = function(id)
        opened = id
    end
    fire("QUEST_LOG_UPDATE")
    for _ = 1, 7 do
        world.now = world.now + 0.5
        tick()
    end
    -- Dungeon & Raid › Consigliate keeps only expeditions: no quest, zone or
    -- profession filters (owner decision B, 2026-12-22).
    mainUi:navigate("activities")
    local activitiesPane = assert(mainUi.activities).pane
    for _, widget in ipairs(widgets) do
        if widget.parent == activitiesPane and widget.scripts.OnClick and shown(widget) then
            assert(
                widget.text ~= runtime.L.experienceModes.quests
                    and widget.text ~= runtime.L.experienceModes.class
            )
        end
    end
    assert(not activeControl(runtime.L.activityOpenQuest) and not activeControl(runtime.L.activityOpenMap))
    equal(mainUi.activities.selected.kind, "dungeon")
    -- Quests moved to Progressione › Esperienza, with the journal and map actions.
    local experienceTab = assert(findControl(runtime.L.rewardExperience))
    experienceTab.scripts.OnClick(experienceTab)
    local experience = assert(mainUi.rewardExperience)
    assert(shown(experience.pane))
    -- The next steps open first, on the whole page; a card opens a zone and
    -- a pressed quest its detail.
    equal(experience.mode, "quests")
    assert(shown(experience.steps) and not shown(experience.questPanel))
    experience:setMode("zones")
    assert(not shown(experience.questPanel))
    experience.steps.scripts.OnClick(experience.steps)
    equal(experience.mode, "quests")
    assert(experience.steps.selected)
    local firstRow = experience.rows[1]
    equal(firstRow.quest.id, 101)
    firstRow.scripts.OnClick(firstRow)
    assert(shown(experience.questPanel))
    assert(activeControl(runtime.L.experienceTrack))
    equal(experience.selectedQuest.id, 101)
    experience.close.scripts.OnClick(experience.close)
    assert(not shown(experience.questPanel))
    firstRow.scripts.OnClick(firstRow)
    local openQuest = assert(activeControl(runtime.L.activityOpenQuest))
    local combat = player.combat
    player.combat = false
    openQuest.scripts.OnClick(openQuest)
    player.combat = combat
    equal(opened, 101)
    -- The map would open behind the window: map buttons close it.
    assert(not mainUi.frame:IsShown(), "the quest map closes the window")
    mainUi:show()
    -- Drawn during a fight, the buttons of the quest come back at its end.
    player.combat = true
    tick()
    assert(not experience.trackQuest:IsEnabled() and not experience.journal:IsEnabled())
    player.combat = false
    tick()
    assert(experience.trackQuest:IsEnabled() and experience.journal:IsEnabled())
    player.combat = combat
    -- A client without that function (owner report, 2026-12-30): only the
    -- button of the journal goes, "Portami qui" stays.
    local openDetails = env.QuestMapFrame_OpenToQuestDetails
    env.QuestMapFrame_OpenToQuestDetails = nil
    experience:refresh(true)
    assert(shown(experience.trackQuest) and not shown(experience.journal))
    env.QuestMapFrame_OpenToQuestDetails = openDetails
    experience:refresh(true)
    assert(shown(experience.journal))
    local offerRow
    for _, row in ipairs(experience.rows) do
        if shown(row) and row.quest and row.quest.id == 102 then
            offerRow = row
        end
    end
    assert(offerRow, "the quest to accept is listed in Esperienza")
    equal(offerRow.state:GetText(), runtime.L.experienceOffer)
    offerRow.scripts.OnClick(offerRow)
    equal(experience.selectedQuest.id, 102)
    local openMap = assert(activeControl(runtime.L.activityOpenMap))
    player.combat = false
    openMap.scripts.OnClick(openMap)
    player.combat = combat
    equal(mapOpened, 42)
    assert(not mainUi.frame:IsShown(), "the zone map closes the window")
    mainUi:show()
    -- The expedition keeps its group action in Dungeon & Raid.
    local expedition = mainUi.core.activities:snapshot().dungeons[1]
    mainUi:navigate("activities", "recommendation", expedition)
    equal(mainUi.activities.selected, expedition)
    local findGroup = assert(activeControl(runtime.L.activityOpenGroup))
    findGroup.scripts.OnClick(findGroup)
    assert(activeControl(runtime.L.signalQuestCount:format(1)))
    local selected
    for _, widget in ipairs(frames) do
        if widget.activity and widget.mark.visible and shown(widget) then
            selected = widget.activity.id
        end
    end
    equal(selected, 77)
    env.C_QuestLog, env.QuestMapFrame_OpenToQuestDetails = journal, nil
    env.C_QuestLine, env.C_Map.OpenWorldMap = nil, originalMapAction
    fire("QUEST_LOG_UPDATE")
    overview.scripts.OnClick(overview)
end
do
    local itemID, nearby =
        274385, {
            name = "Razorfen Downs",
            id = 1001,
            kind = "dungeon",
            dungeonKey = "razorfenDowns",
            activity = { low = 37, high = 46, mapID = 129 },
            quests = {},
            preparation = { { id = 3341, name = "Bring the End", npc = "Andrew Brownell", chain = false } },
            loot = { upgrades = { { id = 274385, name = "Abomination Chain", delta = 2.5 } } },
        }
    local platform = runtime.Platform.new({
        C_Item = {
            GetItemNameByID = function(id)
                return id == itemID and "Abomination Chain" or "Loot " .. id
            end,
        },
        C_Map = {
            GetMapArtLayers = function(id)
                equal(id, 129)
                return { { layerWidth = 256, layerHeight = 256, tileWidth = 256, tileHeight = 256 } }
            end,
            GetMapArtLayerTextures = function(id, layer)
                equal(id, 129)
                equal(layer, 1)
                return { 155000 }
            end,
        },
    })
    local frame, went = makeWidget(), {}
    -- Where the pages of a dungeon send the player.
    local go = setmetatable({}, {
        __index = function(_, name)
            return function(...)
                went = { name, ... }
            end
        end,
    })
    local view = runtime.ActivitiesView.new({
        platform = platform,
        activities = {
            snapshot = function()
                return { dungeons = { nearby }, hasDungeons = true }
            end,
        },
        calendar = {
            canCreate = function()
                return false
            end,
        },
        groups = {
            ready = function()
                return true
            end,
        },
    }, frame, frame, go)
    view.pane:SetWidth(502)
    runtime.DungeonCatalogue.chosen = nil
    view:refresh()
    equal(view.key, "razorfenDowns")
    -- Three chapters: the bosses first, then the quests and the pieces.
    local function chapter(key)
        for _, tab in ipairs(view.strip.tabs) do
            if tab.key == key then
                tab.scripts.OnClick(tab)
            end
        end
        equal(view.chapter, key)
        equal(view.bosses:IsShown(), key == "bosses")
        equal(view.questHost:IsShown(), key == "quests")
        equal(view.lower:IsShown(), key == "loot")
    end
    assert(view.bosses:IsShown() and not view.questHost:IsShown() and not view.lower:IsShown())
    chapter("quests")
    equal(view.quests.ready.strip.title:GetText(), runtime.L.planBefore)
    local first = view.quests.quests[1]
    view.quests:choose(first.id)
    equal(went[1], "quests")
    equal(went[3], first.id)
    chapter("loot")
    local loot = view.details.panels[1]
    equal(loot.rows[1].main:GetText(), "Abomination Chain")
    -- Each item names its boss or other source.
    equal(loot.title:GetText(), runtime.L.activityLootForYou)
    assert(loot.rows[1].sub:GetText():find("Glutton", 1, true))
    loot.rows[1].scripts.OnEnter(loot.rows[1])
    equal(env.GameTooltip.link, "item:" .. itemID)
    loot.rows[1].scripts.OnLeave(loot.rows[1])
    -- The hero shows the addon's own picture of the dungeon, one for each...
    equal(view.heroArt.picture.texture, runtime.Art.painting("CoverRazorfenDowns"))
    for key in pairs(runtime.DungeonData.instances) do
        assert(runtime.Art.custom[key], key)
    end
    -- ...and the map tiles for an instance without any art.
    local alcazCover = runtime.Art.custom.alcazPrison
    runtime.Art.custom.alcazPrison = nil
    view.heroArt:set({ dungeonKey = "alcazPrison", map = 129 })
    runtime.Art.custom.alcazPrison = alcazCover
    local hasMap
    for _, widget in ipairs(widgets) do
        if widget.parent == view.heroArt.canvas and widget.texture == 155000 then
            hasMap = widget:IsShown()
        end
    end
    assert(hasMap)
    -- Events find the dungeon named in their place, or a zone for their kind.
    local Art = runtime.Art
    equal(Art.eventSubject("dungeon", "Ingresso di Maraudon").dungeonKey, "maraudon")
    equal(Art.eventSubject("social", "").file, Art.painting("GuildFire"))
    equal(Art.eventSubject("dungeon", "ovunque").file, Art.painting("GuildFire"))
    equal(Art.eventSubject("pvp", "").file, Art.painting("RepWarsong"))
    -- Class emblems replace the initial; an unknown class keeps it.
    local avatar = runtime.Theme.roundAvatar(env.UIParent, 32)
    Art.setPortrait(avatar, 8)
    assert(avatar.portrait:IsShown() and not avatar.initial:IsShown())
    equal(avatar.portrait.texture, "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
    Art.setPortrait(avatar, 99)
    assert(not avatar.portrait:IsShown() and avatar.initial:IsShown())
    -- A piece opens the loot of its boss.
    loot.rows[1].scripts.OnClick(loot.rows[1])
    equal(went[1], "loot")
    equal(went[2], "razorfenDowns")
    equal(went[3].name, "Glutton")
    equal(went[4], itemID)
    -- A token per boss, with the loot the advice lists; a click opens the guide
    -- of that boss. The way and the enemies have a button each.
    chapter("bosses")
    local stops, glutton = 0, nil
    for _, cell in ipairs(view.route.cells) do
        if cell:IsShown() then
            stops = stops + 1
            glutton = cell.stop.name == "Glutton" and cell or glutton
        end
    end
    equal(stops, (select(2, runtime.DungeonRoute.stops("razorfenDowns"))))
    assert(shown(glutton.better))
    equal(glutton.better.text:GetText(), "1")
    glutton.scripts.OnClick(glutton)
    equal(went[1], "guide")
    equal(went[3], glutton.stop.group)
    view.mobs.scripts.OnClick(view.mobs)
    equal(went[3], "mobs")
    view.way.scripts.OnClick(view.way)
    equal(went[3], "overview")
    -- The path leads back to the list, and across to any other dungeon.
    local path = view:shellPath()
    path[1].open()
    equal(went[1], "list")
    for _, place in ipairs(path[2].menu()) do
        if place.text == "Maraudon" then
            place.open()
        end
    end
    equal(went[1], "dungeon")
    equal(went[2], "maraudon")

    -- Bottini: bosses with portraits, the loot of the chosen one, the
    -- comparison of a selected item, the list of dungeons and the search.
    local measured, painted = 0, {}
    local clock = 100
    platform.api.GetTime = function()
        return clock
    end
    platform.api.SetPortraitTextureFromCreatureDisplayID = function(texture, display)
        if display == 7845 then
            error("no such display")
        end
        texture.display, painted[display] = display, (painted[display] or 0) + 1
    end
    local member = { classID = 8, level = 40 }
    local core = {
        platform = platform,
        character = "fixture",
        roster = { members = { fixture = member } },
        upgrades = {
            personalRevision = 1,
            loadoutOwned = function()
                return { context = { scale = "caster" }, equipment = {} }
            end,
            measure = function(_, id)
                measured = measured + 1
                return nil, id == itemID and "upgradeLoading" or "upgradeIneligible"
            end,
        },
    }
    local journal = runtime.DungeonLootView.new(core, frame, frame, go)
    journal:open("razorfenDowns")
    journal:arrange(900, 900)
    journal:refresh()
    assert(measured > 0 and measured <= 12)
    -- What is the character's own is told again once its builds are known.
    assert(journal.builds and journal.builds == journal.upgrades.builds)
    local groups = runtime.DungeonCatalogue.lootGroups("razorfenDowns").groups
    equal(journal.source, groups[1])
    -- The path lists every source; one opens on its loot.
    local function choose(page, name)
        local steps = page:shellPath()
        local places = steps[#steps].menu()
        for _, place in ipairs(places) do
            if place.text == name then
                place.open()
                return #places
            end
        end
        error("not in the path: " .. name)
    end
    equal(choose(journal, "Glutton"), #groups)
    equal(journal.source.name, "Glutton")
    -- A portrait waits off-screen until its model had time to load.
    journal:open("uldaman")
    local face = journal.head.face
    assert(face.texture and face.texture.parent ~= face and face.stand:IsShown())
    clock = clock + 4
    journal:refresh()
    assert(face.texture.parent == face and not face.stand:IsShown())
    equal(face.texture.display, journal.source.portrait)
    equal(painted[journal.source.portrait], 1)
    journal:open("razorfenDowns")
    -- The arrows go round the sources.
    journal:chooseSource(groups[1])
    journal.head.previous.scripts.OnClick(journal.head.previous)
    equal(journal.source, groups[#groups])
    journal.head.next.scripts.OnClick(journal.head.next)
    equal(journal.source, groups[1])
    journal.audience.buttons.all.scripts.OnClick(journal.audience.buttons.all)
    choose(journal, "Glutton")
    clock = clock + 4
    journal:refresh()
    journal.head.switch.buttons.guide.scripts.OnClick(journal.head.switch.buttons.guide)
    equal(went[1], "guide")
    equal(went[3], journal.source)
    local visible
    for _, row in ipairs(journal.itemRows) do
        if row:IsShown() and row.item.id == itemID then
            visible = row
        end
    end
    equal(visible.name:GetText(), "Abomination Chain")
    visible.scripts.OnEnter(visible)
    equal(env.GameTooltip.link, "item:" .. itemID)
    visible.scripts.OnLeave(visible)
    visible.item.facts = { invType = "INVTYPE_NECK" }
    assert(not journal.drawer:IsShown())
    visible.scripts.OnClick(visible)
    assert(journal.drawer:IsShown() and not journal.drawer.worn:IsShown())
    equal(journal.drawer.gain:GetText(), runtime.L.upgradeLoading)
    visible.scripts.OnClick(visible)
    assert(not journal.drawer:IsShown())
    visible.scripts.OnClick(visible)
    assert(journal.drawer:IsShown())
    journal.drawer.compare.scripts.OnClick(journal.drawer.compare)
    equal(went[1], "upgrade")
    equal(went[2], itemID)
    journal.drawer.close.scripts.OnClick(journal.drawer.close)
    assert(not journal.drawer:IsShown())
    -- The chain is measured again until loaded; the others only once.
    for _ = 1, 10 do
        journal:refresh()
    end
    equal(journal.upgrades.values[itemID], nil)
    local before = measured
    journal:refresh()
    equal(measured, before + 1)
    -- The illustrated list: the suited dungeons are compared too.
    journal:openList()
    assert(journal.picker.pane:IsShown() and not journal.page:IsShown())
    equal(journal:shellPath(), nil)
    before = measured
    journal:refresh()
    assert(measured > before)
    local filters = journal.picker.filters
    equal(filters.selected, "suited")
    local suited = #journal.picker.order
    filters.buttons.raid.scripts.OnClick(filters.buttons.raid)
    for _, entry in ipairs(journal.picker.order) do
        assert(entry.raid)
    end
    filters.buttons.all.scripts.OnClick(filters.buttons.all)
    assert(#journal.picker.order > suited)
    local card = journal.picker.cards[1]
    card.scripts.OnClick(card)
    equal(went[1], "dungeon")
    equal(went[2], card.key)
    -- Below every dungeon the page names the first one to come.
    journal.picker:show(5)
    equal(filters.selected, "all")
    filters.buttons.suited.scripts.OnClick(filters.buttons.suited)
    assert(#journal.picker.order == 1 and journal.picker.note:IsShown())
    -- The search finds the chain among all dungeons and opens its boss.
    journal:openList()
    journal.query = "abomination"
    journal:layoutPage()
    -- The first search asks for every name, once; the next letters for none, not
    -- even for one that the client still has to load.
    local items, asked, late = platform.api.C_Item, {}, 9379
    local known = items.GetItemNameByID
    items.GetItemNameByID = function(id)
        asked[id] = (asked[id] or 0) + 1
        return id ~= late and known(id) or nil
    end
    journal:rebuild(true)
    equal(journal.found, 1)
    equal(asked[late], 1)
    equal(#journal.unread, 1)
    journal.query = "abominatio"
    journal:rebuild(true)
    equal(journal.found, 1)
    equal(asked[late], 1)
    items.GetItemNameByID = known
    journal.query = "abomination"
    for _ = 1, 30 do
        journal:refresh()
    end
    assert(not journal:namesPending() and journal.results:IsShown())
    equal(journal.sections[1].dungeon.key, "razorfenDowns")
    equal(journal.sections[1].rows[1].id, itemID)
    for _, row in ipairs(journal.itemRows) do
        if row:IsShown() and row.item.id == itemID then
            visible = row
        end
    end
    visible.scripts.OnClick(visible)
    equal(went[1], "loot")
    journal:open(went[2], went[3], went[4])
    equal(journal.key, "razorfenDowns")
    equal(journal.source.name, "Glutton")
    equal(journal.selected.id, itemID)
    assert(not journal.picker.pane:IsShown() and journal.page:IsShown())

    -- Guida: same dungeon as the loot, one stop at a time.
    local guide = runtime.DungeonGuideView.new(core, frame, frame, go)
    guide:arrange(900, 900)
    guide:refresh()
    equal(guide.key, "razorfenDowns")
    equal(guide.head.name:GetText(), runtime.L.dungeonGuideOverview)
    local function pick(name)
        choose(guide, name)
        equal(guide.head.name:GetText(), name)
    end
    local function shownBlocks(name)
        local count = 0
        for _, block in ipairs(guide.blocks.pools[name] or {}) do
            count = count + (block:IsShown() and 1 or 0)
        end
        return count
    end
    pick(runtime.L.dungeonGuideMobs)
    equal(shownBlocks("card"), #runtime.DungeonGuide.get("razorfenDowns").mobs)
    equal(shownBlocks("drawing"), 0)
    pick("Amnennar the Coldbringer")
    equal(shownBlocks("card"), 4)
    equal(shownBlocks("step"), 3)
    equal(shownBlocks("drawing"), 1)
    guide.head.switch.buttons.loot.scripts.OnClick(guide.head.switch.buttons.loot)
    equal(went[1], "loot")
    equal(went[2], "razorfenDowns")
    equal(went[3].name, "Amnennar the Coldbringer")
    guide.head.previous.scripts.OnClick(guide.head.previous)
    assert(guide.chosen.group ~= went[3])
    -- A narrow page stacks what a wide one puts side by side.
    guide:arrange(560, 700)
    equal(shownBlocks("drawing"), 1)
    guide:arrange(900, 900)
    -- An encounter no guide describes says so and draws nothing.
    runtime.DungeonGuide.get("zulfarrak").bosses[10081] = nil
    guide:open("zulfarrak", { index = 1 })
    equal(guide.chosen.kind, "overview")
    pick("Dustwraith")
    equal(shownBlocks("card"), 0)
    equal(shownBlocks("drawing"), 0)
    -- The maps show the faces of the bosses; a click opens the encounter.
    guide:open("sunkenTemple")
    local function mapped()
        local list = {}
        for _, pane in ipairs(guide.blocks.pools.drawing) do
            for key, pool in pairs(pane.diagram.pools) do
                for _, token in ipairs(pool) do
                    if pane:IsShown() and token:IsShown() and key:find("boss", 1, true) then
                        list[#list + 1] = token
                    end
                end
            end
        end
        return list
    end
    local faces = mapped()
    equal(#faces, 15)
    for _, token in ipairs(faces) do
        assert(token.stand:IsShown())
    end
    clock = clock + 4
    guide:refresh()
    for _, token in ipairs(faces) do
        assert(token.texture.parent == token and not token.stand:IsShown())
        equal(token.texture.display, token.group.portrait)
    end
    faces[1].scripts.OnMouseUp(faces[1], "LeftButton")
    equal(guide.chosen.group, faces[1].group)
    guide:open("uldaman", "mobs")
    equal(guide.chosen.kind, "mobs")
    -- A page opened without a dungeon keeps the last one seen.
    local another = runtime.DungeonGuideView.new(core, frame, frame, go)
    another:refresh()
    equal(another.key, "uldaman")
    -- Inside a dungeon the menu opens that dungeon.
    local instance = platform.api.GetInstanceInfo
    platform.api.GetInstanceInfo = function()
        return "Maraudon", "party", 1, "", 5, 0, false, 349
    end
    equal(runtime.DungeonLootModel.current(platform), "maraudon")
    platform.api.GetInstanceInfo = instance
end
do
    -- Guida di classe: the player's own build, its talents and a
    -- rotation that moves only while it is on screen.
    local Guide, L = runtime.ClassGuide, runtime.L
    local values = {}
    for spell, rank in pairs(Guide.parse(11, "050022-5023030212310112501-055")) do
        values[#values + 1] = { spellID = spell, rank = rank }
    end
    local committed = { values = values }
    local core = {
        character = "druid",
        roster = { members = { druid = { classID = 11, level = 60 } } },
        platform = runtime.Platform.new({
            C_Item = {
                GetItemNameByID = function(id)
                    return id ~= 13455 and "Item " .. id or nil
                end,
            },
        }),
        profiles = {
            localProfile = function()
                return {}
            end,
            scoringProfile = function()
                return { combat = { role = "TANK" }, talents = committed, buildStatus = "committed" }
            end,
        },
    }
    local frame = makeWidget()
    local view = runtime.ClassGuideView.new(core, frame, frame)
    view.pane:SetSize(900, 700)
    view:refresh()
    view:arrange(900, 700)
    equal(view.build.id, "feralBear")
    local function count(name)
        local shownBlocks = 0
        for _, block in ipairs(view.blocks.pools[name] or {}) do
            shownBlocks = shownBlocks + (block:IsShown() and 1 or 0)
        end
        return shownBlocks
    end
    local function open(section)
        for _, tab in ipairs(view.strip.tabs) do
            if tab.key == section then
                tab.scripts.OnClick(tab)
            end
        end
        for _, tab in ipairs(view.strip.tabs) do
            assert(not tab:IsShown() or tab.marker:IsShown() == (tab.key == section))
        end
    end
    equal(count("entry"), 0)
    equal(count("mistake"), #view.build.mistakes)
    equal(count("flow"), 1)
    equal(count("rules"), 1)
    open("talents")
    equal(count("trees"), 1)
    equal(count("entry"), #view.build.why)
    equal(
        view:talentAdvice(view.build.layouts[1], Guide.ranks(11, view.build.layouts[1]), view:ownRanks()),
        L.classGuideSame
    )
    open("gear")
    equal(count("stat"), #Guide.stats(11, view.build.model))
    equal(count("trees"), 0)
    assert(view.missing[13455])
    core.platform.api.C_Item.GetItemNameByID = function(id)
        return "Item " .. id
    end
    view:itemInfoUpdated(13455)
    assert(not view.missing[13455])
    open("rotation")
    -- What an ability does is said once: the list has only those out of the order.
    local ordered, others = {}, 0
    for _, row in ipairs(view.build.priority) do
        ordered[row[1]] = true
    end
    for _, spell in ipairs(view.build.spells) do
        others = others + (ordered[spell[1]] and 0 or 1)
    end
    equal(count("entry"), #view.build.priority + others)
    equal(view.blocks.pools.entry[1].about, view.build.spells[2][3])
    local animation = view.player
    local advance = animation.pane.scripts.OnUpdate
    equal(animation.shown, 1)
    local started = animation.time
    advance(animation.pane, 0.05)
    assert(animation.time > started)
    local moved = animation.time
    animation.play.scripts.OnClick(animation.play)
    advance(animation.pane, 0.05)
    equal(animation.time, moved)
    equal(animation.play.label:GetText(), L.classGuidePlay)
    -- One ability at a time, and round again after the last.
    for index = 2, #animation.events do
        animation.next.scripts.OnClick(animation.next)
        equal(animation.shown, index)
    end
    animation.next.scripts.OnClick(animation.next)
    equal(animation.shown, 1)
    animation.previous.scripts.OnClick(animation.previous)
    equal(animation.shown, #animation.events)
    -- Back to a phase, to its beginning again, and to any ability.
    animation.tabs[2].scripts.OnClick(animation.tabs[2])
    equal(animation.phase, 2)
    equal(animation.shown, animation.phases[2].first)
    assert(not animation.paused)
    animation.next.scripts.OnClick(animation.next)
    equal(animation.phase, 2)
    animation.again.scripts.OnClick(animation.again)
    equal(animation.shown, animation.phases[2].first)
    animation.icons[5].scripts.OnClick(animation.icons[5])
    equal(animation.shown, 5)
    assert(animation.paused)
    animation.play.scripts.OnClick(animation.play)
    for _ = 1, 40 do
        advance(animation.pane, 0.1)
    end
    assert(animation.shown == 6 and animation.time < animation.length)
    -- The other rotation of the same build.
    local choice = view.blocks.pools.rotationBar[1].buttons[2]
    choice.scripts.OnClick(choice)
    equal(animation.rotation, view.build.rotations[2][2])
    -- Against players: the build most like this one, with its own chapters.
    view:openShellTab("pvp")
    equal(view:shellTab(), "pvp")
    equal(view.build.id, "pvpCarrier")
    open("versus")
    equal(count("entry"), 9)
    view:openShellTab()
    equal(view:shellTab(), nil)
    equal(view.build.id, "feralBear")
    equal(view.section, "overview")
    for _, build in ipairs(Guide.get(11).builds) do
        view:chooseMode(build.mode)
        view:chooseBuild(build.id)
        equal(view.name:GetText(), build.name)
        equal(view.build.id, build.id)
        for section in pairs(L.classGuideSections) do
            if section ~= "versus" or build.mode == "pvp" then
                open(section)
            end
        end
    end
    -- The words about the mouse are there only when an ability of the order has
    -- a description: none has in Fury against players.
    local function hinted(page)
        for _, line in ipairs(page.blocks.pools.text) do
            if line:IsShown() and line:GetText() == L.classGuideAboutHint then
                return true
            end
        end
        return false
    end
    view:open("rotation", "feralBear")
    assert(hinted(view))
    core.roster.members.druid.classID = 1
    local fury = runtime.ClassGuideView.new(core, frame, frame)
    fury.pane:SetSize(900, 700)
    fury:refresh()
    fury:arrange(900, 700)
    fury:open("rotation", "pvpWarriorFury")
    equal(fury.build.id, "pvpWarriorFury")
    assert(not hinted(fury))
    -- "Avanti" of the two rotations is not to be found by the tests that follow.
    for _, page in ipairs({ view, fury }) do
        page:choose("overview")
    end
    core.roster.members.druid.classID = 11
    -- Missioni: every class, race and way draws, also in a small window; the
    -- page follows the journal and opens the quest Home asks for.
    local done = {}
    core.platform.api.C_QuestLog = {
        IsQuestFlaggedCompleted = function(id)
            return done[id] == true
        end,
        IsOnQuest = function(id)
            return done[id] == "active"
        end,
        GetQuestObjectives = function()
            return { {} }
        end,
    }
    local member = core.roster.members.druid
    for _, size in ipairs({ { 900, 700 }, { 500, 460 } }) do
        for _, classID in ipairs(Guide.classes()) do
            for _, race in ipairs({ 2, 5, 6, 8, 34 }) do
                member.classID, member.raceID = classID, race
                local page = runtime.ClassGuideView.new(core, frame, frame)
                page.pane:SetSize(size[1], size[2])
                page:refresh()
                page:arrange(size[1], size[2])
                if page:hasQuests() then
                    page:openShellTab("quests")
                    equal(page:shellTab(), "quests")
                    for _, row in ipairs(page.quests) do
                        for way = 1, #row.paths do
                            page:chooseQuest(row.chain.id, way)
                            equal(page.title:GetText(), row.chain.name)
                            equal(page.blocks.used.questStep, #row.paths[way].steps)
                        end
                    end
                end
            end
        end
    end
    member.classID, member.raceID = 11, 6
    local page = runtime.ClassGuideView.new(core, frame, frame)
    page.pane:SetSize(900, 700)
    page:refresh()
    page:arrange(900, 700)
    done[27], done[28] = true, "active"
    page:openQuest(30)
    equal(page:currentQuest().reading.current, 2)
    equal(page.caption:GetText(), L.classQuestSummary:format(0, #page.quests))
    -- The step to do now is open, with its map; the others are a line.
    local steps = page.blocks.pools.questStep
    local function onlyOpen(index)
        for number = 1, page.blocks.used.questStep do
            local step = steps[number]
            equal(step.open, number == index)
            equal(step:GetHeight() > 44, step.open)
            equal(step.map ~= nil and step.map.pane:IsShown(), step.open)
        end
    end
    page:chooseQuest(page.quest)
    onlyOpen(2)
    equal(steps[2].name:GetText(), "Trial of the Lake")
    done[28] = true
    page:refresh()
    onlyOpen(3)
    equal(steps[3].name:GetText(), "Trial of the Sea Lion")
    -- A click opens another step with its map in place of the open one, a
    -- second click closes it.
    steps[1].scripts.OnClick(steps[1])
    onlyOpen(1)
    equal(page.questMapPane, steps[1].map)
    assert(not steps[1].go:IsShown())
    steps[1].scripts.OnClick(steps[1])
    onlyOpen(0)
    steps[3].scripts.OnClick(steps[3])
    onlyOpen(3)
    equal(page.questOpen, nil)
    assert(steps[3].go:IsShown())
    -- A name in a sentence, a number of the map and its row open the same place.
    page:openQuest(81924)
    local step, opened = page.blocks.pools.questStep[1], nil
    local openMap = runtime.WorldMap.open
    runtime.WorldMap.open = function(_, map, x, y, name)
        opened = { map, x, y, name }
    end
    local target
    for index, link in ipairs(step.links) do
        target = link.name == "Gordunni Warlock" and index or target
    end
    assert(
        step.lines[2].text:GetText():find("|Haddon:Viperium:" .. target .. "|hGordunni Warlock|h", 1, true)
    )
    step.words.scripts.OnHyperlinkEnter(step.words, "addon:Viperium:" .. target)
    step.words.scripts.OnHyperlinkClick(step.words, "addon:Viperium:" .. target)
    equal(table.concat(opened, " "), "1444 61.3 56 Gordunni Warlock")
    local map = page.questMapPane
    equal(map.rows[3].name:GetText(), "Gordunni Warlock, livello 43-44")
    equal(map.marks[3].number:GetText(), "3")
    for _, control in ipairs({ map.marks[3], map.rows[3] }) do
        opened = nil
        control.scripts.OnEnter(control)
        control.scripts.OnLeave(control)
        control.scripts.OnClick(control)
        equal(opened[2], 61.3)
    end
    runtime.WorldMap.open = openMap
    -- A quest asked for by another page opens on its step.
    page:openQuest(27)
    onlyOpen(1)
    equal(page.scroll:GetVerticalScroll(), 0)
    -- With many steps done, a long one opens on the step to do now, under the
    -- last done one; a new layout leaves the page where the player moved it.
    local long = page.quests[1]
    for _, row in ipairs(page.quests) do
        long = #row.steps > #long.steps and row or long
    end
    assert(#long.steps >= 4)
    page.scroll:SetHeight(200)
    for index = 1, #long.steps - 1 do
        done[long.reading.states[index].quest] = true
    end
    page:showQuests()
    page:chooseQuest(long.chain.id)
    onlyOpen(#long.steps)
    equal(page.scroll:GetVerticalScroll(), steps[#long.steps].top - 50)
    page.scroll:SetVerticalScroll(10)
    page:layoutPanel()
    equal(page.scroll:GetVerticalScroll(), 10)
    for index = 1, #long.steps - 1 do
        done[long.reading.states[index].quest] = nil
    end
    page:openQuest(27)
    -- The rewards are pictures: what the page says of them is in the tooltip.
    local pictures = 0
    for _, icon in ipairs(page.questStripUp.icons) do
        if icon:IsShown() then
            pictures = pictures + 1
            assert(icon.itemNote or icon.said and icon.lines[1])
        end
    end
    equal(pictures, #runtime.ClassGuideQuests.rewards(page:currentQuest().chain, 6))
    page:openShellTab()
    assert(page.strip:IsShown() and not page.head:IsShown() and not page.list:IsShown())
    assert(page.builds:IsShown() and page.name:GetText() == page.build.name)
end
do
    -- The guide on screen follows the level and the talents of the player until
    -- another build is chosen, and what it says of the player follows the pieces.
    local Guide, L = runtime.ClassGuide, runtime.L
    local function learned(build)
        local values = {}
        for spell, rank in pairs(Guide.ranks(11, Guide.build(11, build).layouts[1])) do
            values[#values + 1] = { spellID = spell, rank = rank }
        end
        return { values = values }
    end
    local member = { classID = 11, raceID = 6, level = 59 }
    local profile = { combat = { role = "DAMAGER" }, buildStatus = "pending" }
    local names, expertise = {}, 3
    local core = {
        character = "druid",
        roster = { members = { druid = member } },
        platform = runtime.Platform.new({
            GetExpertise = function()
                return expertise
            end,
            C_Item = {
                GetItemNameByID = function(id)
                    return names[id]
                end,
            },
        }),
        profiles = {
            localProfile = function()
                return {}
            end,
            scoringProfile = function()
                return profile
            end,
        },
    }
    local frame = makeWidget()
    local function opened()
        local view = runtime.ClassGuideView.new(core, frame, frame)
        view.pane:SetSize(900, 700)
        view:refresh()
        view:arrange(900, 700)
        return view
    end
    -- A build chosen before the client gave the talents is not taken away.
    local chosen, view = opened(), opened()
    chosen:chooseBuild("feralBear")
    profile = { combat = profile.combat, buildStatus = "committed", talents = learned("feralCat") }
    for _, page in ipairs({ chosen, view }) do
        page:refresh()
    end
    equal(chosen.build.id, "feralBear")
    equal(view.build.id, "druidLeveling")
    member.level = 60
    view:refresh()
    equal(view.build.id, "feralCat")
    equal(view.buildIcon.name, Guide.build(11, "feralCat").name)
    profile = { combat = profile.combat, buildStatus = "committed", talents = learned("druidBalance") }
    view:refresh()
    equal(view.build.id, "druidBalance")
    view:chooseBuild("feralCat")
    profile = { combat = profile.combat, buildStatus = "committed", talents = learned("feralBear") }
    view:refresh()
    equal(view.build.id, "feralCat")
    -- Expertise after a piece was put on.
    view:choose("gear")
    local function now()
        for _, entry in ipairs(view.blocks.pools.entry) do
            if entry:IsShown() and entry.name:GetText() == L.upgradeStats.expertise then
                return entry.chip.label:GetText()
            end
        end
    end
    equal(now(), L.classGuideNow:format("3"))
    expertise = 5
    view:refresh()
    equal(now(), L.classGuideNow:format("5"))
    -- The name of an item in a picture arrives after the page.
    view:open("play", "feralBear")
    assert(view.missing[13446])
    local function named(name)
        for _, block in ipairs(view.blocks.pools.flow) do
            for _, icon in ipairs(block.icons) do
                if icon:IsShown() and icon.name == name then
                    return true
                end
            end
        end
    end
    assert(named(L.classGuideItemLoading))
    names[13446] = "Pozione"
    view:itemInfoUpdated(13446)
    assert(named("Pozione") and not named(L.classGuideItemLoading))
end
do
    -- A class quest with work in several zones: the map follows the
    -- objective still to do, where the map button leads.
    local L = runtime.L
    local objectives, marked = {}, nil
    for index = 1, 3 do
        objectives[index] = { type = "item", text = "Oggetto", finished = false }
    end
    local platform = runtime.Platform.new({
        C_QuestLog = {
            IsQuestFlaggedCompleted = function(id)
                return id < 1712
            end,
            IsOnQuest = function(id)
                return id == 1712
            end,
            GetQuestObjectives = function()
                return objectives
            end,
            GetQuestsOnMap = function()
                return { { questID = 1712, x = 0.5, y = 0.5 } }
            end,
        },
        GetQuestUiMapID = function()
            return marked
        end,
        C_Map = {
            GetMapInfo = function(map)
                return { name = "Zona " .. map }
            end,
        },
    })
    local core = {
        character = "warrior",
        roster = { members = { warrior = { classID = 1, raceID = 2, level = 40 } } },
        platform = platform,
        profiles = {
            localProfile = function()
                return {}
            end,
            scoringProfile = function() end,
        },
    }
    local frame = makeWidget()
    local page = runtime.ClassGuideView.new(core, frame, frame)
    page.pane:SetSize(900, 700)
    page:refresh()
    page:arrange(900, 700)
    page:openQuest(1712)
    local function leads(goal, onMap)
        page:refresh()
        equal(page.questMapPane.marks[1].place.map, onMap or goal)
        if not marked then
            equal(runtime.Navigation.questPlace(platform, 1712).map, goal)
        end
    end
    leads(1416)
    objectives[1].finished = true
    leads(1434)
    objectives[2].finished = true
    leads(1417)
    -- The mark of the client wins; on a map the step does not list, the map
    -- stays on the first zone of the work.
    marked = 1434
    leads(1434)
    marked = 1411
    leads(1411, 1416)
    -- Who takes the quest back is not where it begins, even without a name.
    equal(page:questPlaceName({}, { kind = "finish" }), L.classQuestGive)
    equal(page:questPlaceName({}, { kind = "start" }), L.classQuestTake)
    equal(page:questPlaceName({}, { kind = "work" }), L.classQuestWork)
end
-- Panoramica: the followed guides, what else could be followed and the guild
-- below. The list belongs to the character and starts from the addon's choice.
do
    local home, Guides = mainUi.dashboard, runtime.Guides
    local guides = Guides.of(mainUi.core)
    equal(guides:own(), nil)
    local ubrs, onyxia = Guides.id("access", "ubrs"), Guides.id("access", "onyxia")
    local function visible(list)
        local count = 0
        for _, card in ipairs(list) do
            count = count + (shown(card) and 1 or 0)
        end
        return count
    end
    local before = #guides:cards()
    equal(visible(home.followed), before)
    assert(not guides:follows(ubrs))
    assert(guides:follow(ubrs, true) and guides:follow(onyxia, true))
    home:refresh(true)
    equal(#guides:own(), before + 2)
    equal(visible(home.followed), before + 2)
    local card = home.followed[before + 1]
    equal(card.kind:GetText(), runtime.L.guideKinds.access)
    equal(card.count:GetText(), runtime.L.guideStep:format(1, 5))
    equal(card.text:GetText(), runtime.L.accessKeyRoutes.ubrs[1][1])
    card.scripts.OnClick(card)
    equal(mainUi.page, "rewardAccess")
    overview.scripts.OnClick(overview)
    -- The panel removes one and goes back to the first choice.
    home:openSettings()
    local remove
    for _, row in ipairs(homeSettings.followed.rows) do
        remove = shown(row) and row.id == ubrs and row.button or remove
    end
    assert(remove).scripts.OnClick(remove)
    assert(not guides:follows(ubrs) and guides:follows(onyxia))
    homeSettings.resetButton.scripts.OnClick(homeSettings.resetButton)
    equal(guides:own(), nil)
    equal(visible(home.followed), before)
    homeSettings.done.scripts.OnClick(homeSettings.done)
    assert(shownText(runtime.L.homeLendHand) and shownText(runtime.L.homeUpcomingEvents))
    -- An event after the next days has its date, or it would look like the one
    -- of this week.
    local Date, at = runtime.CalendarDate, mainUi.core.platform:serverTime()
    local function eventWhen(start)
        function home.events()
            return { { page = "calendar", key = "x", title = "Prova", start = start } }
        end
        home:refresh(true)
        home.events = nil
        return home.eventsColumn.rows[1].meta:GetText()
    end
    local noon = Date.midnight(Date.toRome(at)) + 43200
    local _, month, day, _, _, weekday = Date.parts(noon + 7 * Date.day)
    local name = runtime.L.homeWeekdaysShort[weekday]
    equal(
        eventWhen(Date.fromRome(noon + 7 * Date.day)),
        ("%s %d %s 12:00"):format(name, day, runtime.L.calendarMonths[month]:sub(1, 3):lower())
    )
    name = runtime.L.homeWeekdaysShort[weekday % 7 + 1]
    equal(eventWhen(Date.fromRome(noon + Date.day)), name .. " 12:00")
    -- With a full list a suggestion has no "Segui": there is no place for it.
    function home.discoveries()
        return { { title = "Prova", subject = {}, page = "rewardAccess", target = "ubrs", follow = ubrs } }
    end
    home:refresh(true)
    local open, follow = unpack(home.discovered[1].buttons)
    assert(shown(open) and shown(follow))
    for _, faction in ipairs(runtime.ReputationGuide.factions) do
        guides:follow(Guides.id("reputation", faction.id), true)
    end
    equal(#guides:cards(), Guides.limit)
    home:refresh(true)
    assert(shown(open) and not shown(follow))
    guides:reset()
    home:refresh(true)
    follow.scripts.OnClick(follow)
    equal(guides:follows(ubrs), before + 1)
    guides:reset()
    home.discoveries = nil
    home:refresh(true)
end
-- Reputazioni: a faction that starts below Neutral is under way as soon as
-- its standing moves, and its card shows it.
do
    local standings = env.C_Reputation
    env.C_Reputation = {
        GetFactionDataByID = function(id)
            return id == 576
                    and {
                        factionID = id,
                        name = "Timbermaw Hold",
                        reaction = 3,
                        currentReactionThreshold = -3000,
                        nextReactionThreshold = 0,
                        currentStanding = -1000,
                    }
                or nil
        end,
    }
    runtime.ReputationGuide.invalidate()
    mainUi:navigate("reputations")
    tick()
    local page = mainUi.reputations
    page:choose("started")
    local cards = 0
    for _, card in ipairs(page.cards) do
        cards = cards + (card.visible and 1 or 0)
    end
    equal(cards, 1)
    equal(page.cards[1].title:GetText(), "Timbermaw Hold")
    equal(page.cards[1].count:GetText(), runtime.HomeAdvice.standingName(3))
    equal(page.cards[1].data.fraction, 2 / 3)
    -- One road: the stage of now is open with what gives points and how many
    -- are left, the stages behind are one line and the later ones a click away.
    local Reputation, guide = runtime.ReputationGuide, page.guide
    local L, rankName = runtime.L, runtime.HomeAdvice.standingName
    local function visible(name, field)
        local texts = {}
        local pool = (guide.road.pools[name] or {})
        for _, block in ipairs(pool) do
            if block.visible then
                texts[#texts + 1] = (field and block[field] or block):GetText() or ""
            end
        end
        return table.concat(texts, "\n")
    end
    local function sources(field)
        local texts = {}
        for _, row in ipairs(guide.road.pools.stage[1].blocks.pools.source) do
            texts[#texts + 1] = row.visible and row[field]:GetText() or nil
        end
        return table.concat(texts, "\n")
    end
    local function road(id, level, rank, missing, completed)
        local now = { level = level, skills = {}, completed = completed }
        local row = { rank = rank, standing = Reputation.floors[rank + 1] - missing }
        guide:draw(Reputation.status(Reputation.faction(id), row, now), now)
    end
    guide:show("climb")
    road(576, 60, 6, 500)
    equal(guide.standing.rank:GetText(), rankName(6))
    equal(guide.standing.missing:GetText(), L.reputationMissing:format("500", rankName(7)))
    equal(visible("past", "title"), L.reputationPhaseRange:format(rankName(3), rankName(5)))
    equal(visible("stage", "title"), L.reputationPhaseRange:format(rankName(6), rankName(7)))
    equal(visible("fold", "title"), L.reputationPhaseRange:format(rankName(7), rankName(8)))
    assert(sources("left"):find(L.reputationTimesShort:format("100"), 1, true))
    road(576, 60, 6, 1)
    assert(sources("left"):find(L.reputationTimesShortOne, 1, true))
    -- A source opens in its place, and closes at a second click.
    local function texts()
        local pool, total = guide.road.pools.stage[1].blocks.pools.text, 0
        for _, text in ipairs(pool) do
            total = total + (text.visible and 1 or 0)
        end
        return total
    end
    local before = texts()
    local rows = guide.road.pools.stage[1].blocks.pools.source
    rows[#rows].scripts.OnClick(rows[#rows])
    assert(texts() > before)
    rows[#rows].scripts.OnClick(rows[#rows])
    equal(texts(), before)
    local later = guide.road.pools.fold[1]
    later.scripts.OnClick(later)
    assert(visible("source", "name") ~= "")
    -- At Exalted everything is behind; a reputation that starts at Neutral does
    -- not speak of the standings under it.
    local all = { level = 60, skills = {} }
    guide:draw(Reputation.status(Reputation.faction(470), { rank = 8, standing = 42000 }, all), all)
    equal(visible("past", "title"), L.reputationPhaseRange:format(rankName(4), rankName(8)))
    equal(visible("stage", "title"), "")
    equal(visible("fold", "title"), "")
    for _, faction in ipairs(Reputation.factions) do
        for rank = 1, 7 do
            for _, chapter in ipairs({ "climb", "quests", "rewards" }) do
                guide.chapter = chapter
                road(faction.id, 60, rank, 1)
            end
        end
    end
    -- The card of a reward speaks of the version on show, not of the one the
    -- character can already use.
    local rewards, faction, reward = page.rewardsPage, Reputation.faction(889), nil
    for _, entry in ipairs(faction.rewards) do
        reward = reward or entry.versions and not entry.skill and entry
    end
    local context = { level = reward.versions[2][1], skills = {} }
    rewards:draw(Reputation.status(faction, nil, context), context)
    rewards:choose(reward)
    equal(rewards.need:GetText(), runtime.L.reputationUsable)
    local best = rewards.versions[#reward.versions]
    best.scripts.OnClick(best)
    local needed = runtime.L.reputationNeedLevel:format(reward.versions[1][1])
    equal(rewards.need:GetText(), runtime.L.reputationOtherSkill:format(needed))
    env.C_Reputation = standings
    runtime.ReputationGuide.invalidate()
    page:choose(nil)
    overview.scripts.OnClick(overview)
end
-- Home has no goal shortcuts: Equipaggiamento opens from the menu.
do
    local progression = assert(activeControl(runtime.L.navigationNames.equipment))
    progression.scripts.OnClick(progression)
    assert(shown(upgrades) and mainUi.page ~= "overview")
    overview.scripts.OnClick(overview)
    equal(mainUi.page, "overview")
end
do
    local ctx = {
        runtime = runtime,
        equal = equal,
        activeControl = activeControl,
        shown = shown,
        env = env,
        world = world,
        tick = tick,
        fire = fire,
        widgets = widgets,
        overview = overview,
        player = player,
        ui = mainUi,
    }
    assert(loadfile("tests/recovery_ui_events.lua"))("access-experience")(ctx)
    overview.scripts.OnClick(overview)
end
local window = membersWindow
local width, height = window:GetWidth(), window:GetHeight()
window:SetSize(916, 622)
tick()
window:SetSize(724, 542)
tick()
assert(not activeControl(runtime.L.membersNext))
-- The menu lists one entry for each thing a member looks for; the options have
-- no entry and open from the gear of the bar.
assert(tournamentsTab.available and admin.available)
do
    local names, railItems = runtime.L.navigationNames, {}
    for _, widget in ipairs(widgets) do
        if widget.parent == mainUi.rail and widget.group and shown(widget) then
            railItems[#railItems + 1] = widget.text
        end
    end
    equal(
        table.concat(railItems, ","),
        table.concat({
            runtime.L.overview,
            -- Level 24: Percorso BIS comes at 56.
            names.equipment,
            names.class,
            names.professions,
            names.quests,
            names.dungeons,
            names.reputations,
            names.discoveries,
            names.help,
            names.crafting,
            names.goals,
            names.events,
            names.guild,
        }, ",")
    )
    -- Who had the addon before keeps the narrow menu until they ask; the names
    -- come with the wide one, which a small window does not have room for.
    mainUi.core.settings.railWide = nil
    window:SetSize(1120, 720)
    tick()
    local toggle, helpItem = mainUi.railToggle, mainUi.railItems.dungeons
    assert(mainUi.railCollapsed and not shown(helpItem.label))
    toggle.scripts.OnClick(toggle)
    assert(shown(helpItem.label) and mainUi.core.settings.railWide)
    window:SetSize(724, 542)
    tick()
    assert(mainUi.railCollapsed and not shown(toggle) and not shown(helpItem.label))
    window:SetSize(1120, 720)
    tick()
    assert(not mainUi.railCollapsed and shown(toggle))
    toggle.scripts.OnClick(toggle)
    assert(mainUi.railCollapsed and mainUi.core.settings.railWide == nil)
    -- The card of an entry lists its pages and opens them.
    helpItem.scripts.OnEnter(helpItem)
    local flyout = mainUi.flyout
    assert(shown(flyout) and flyout.title:GetText() == names.dungeons)
    local last = flyout.rows[2]
    assert(shown(last) and last.page)
    -- The description is parted from the pages, which look like buttons.
    assert(shown(flyout.line) and last.edges and last.sign)
    last.scripts.OnClick(last)
    equal(mainUi.page, last.page)
    assert(not shown(flyout))
    -- A page of its own has no list, and the card leaves with the mouse.
    mainUi.railItems.equipment.scripts.OnEnter(mainUi.railItems.equipment)
    assert(shown(flyout) and not shown(flyout.rows[1]) and not shown(flyout.line))
    flyout.scripts.OnUpdate(flyout, 1)
    assert(not shown(flyout))
    -- What can be ordered and the artisan profile are tabs of Artigianato.
    local catalogTab = mainUi.tabs["crafting#catalog"]
    mainUi:navigate("crafting")
    assert(shown(catalogTab) and catalogTab.enabled)
    catalogTab.scripts.OnClick(catalogTab)
    equal(mainUi.crafting.screen, "catalog")
    assert(not catalogTab.enabled and mainUi.tabs.crafting.enabled)
    mainUi:navigate("crafting")
    equal(mainUi.crafting.screen, "board")
    -- Tesoro: balance and Movimenti from race prizes, the shop inactive.
    local guild = mainUi.core.guild
    guild.competitionResults = guild.competitionResults or {}
    local prizeKey = player.guid .. ":" .. string.rep("c", 16)
    guild.competitionResults[prizeKey] = {
        id = prizeKey,
        kind = "competition",
        at = env.GetServerTime() - 60,
        hidden = false,
        title = "Caccia nelle Paludi",
        participants = { [player.guid] = { team = 0, won = true } },
        prizes = { 1240, 0, 0 },
        standings = { { rank = 1, members = { player.guid } } },
    }
    -- The balance in the bar opens Gilda on Scaglie.
    mainUi.scaglieBox.scripts.OnClick(mainUi.scaglieBox)
    equal(mainUi.page, "treasury")
    equal(mainUi.heading:GetText(), runtime.L.navigationNames.guild)
    assert(shownText("1.240"))
    assert(shownText("+1.240"))
    assert(shownText("Caccia nelle Paludi · 1°"))
    assert(shownText(runtime.L.treasuryInactive))
    guild.competitionResults[prizeKey] = nil
    local gear
    for _, widget in ipairs(widgets) do
        if widget.tooltip == runtime.L.navigationNames.tools then
            gear = widget
        end
    end
    assert(shown(gear) and not shown(admin))
    gear.scripts.OnClick(gear)
    equal(mainUi.page, "options")
    equal(mainUi.heading:GetText(), runtime.L.navigationNames.tools)
    assert(shown(admin) and not shown(tournamentsTab))
    admin.scripts.OnClick(admin)
    assert(admin.marker:IsShown() and not admin.enabled)
    local events = assert(activeControl(runtime.L.navigationNames.events))
    events.scripts.OnClick(events)
    equal(mainUi.heading:GetText(), runtime.L.navigationNames.events)
    assert(shown(tournamentsTab) and not shown(admin))
    tournamentsTab.scripts.OnClick(tournamentsTab)
    overview.scripts.OnClick(overview)
    assert(overview.marker:IsShown() and not shown(mainUi.tabStrip))
    -- With a number, the event of today, it opens the page that counts it.
    equal(mainUi.pageCounts.calendar, 1)
    events.scripts.OnClick(events)
    equal(mainUi.page, "calendar")
    -- Without one it reopens on its last tab.
    tournamentsTab.scripts.OnClick(tournamentsTab)
    overview.scripts.OnClick(overview)
    mainUi.pageCounts = {}
    events.scripts.OnClick(events)
    equal(mainUi.page, "tournaments")
    -- Scoperte opens on the special items every time; a link to a running
    -- holiday still opens the holidays.
    local runningEvents = runtime.WorldEvents.active
    runtime.WorldEvents.active = function()
        return runningEvents(1798286400) -- 26 December 2026, 13:00.
    end
    mainUi:navigate("worldEvents", nil, "winterVeil")
    equal(mainUi.page, "worldEvents")
    local collectionTab, worldEventsTab = mainUi.tabs.collection, mainUi.tabs.worldEvents
    assert(shown(collectionTab) and shown(worldEventsTab))
    assert(collectionTab.point[2] < worldEventsTab.point[2], "Collezione is the first tab")
    overview.scripts.OnClick(overview)
    local discoveries = assert(activeControl(runtime.L.navigationNames.discoveries))
    discoveries.scripts.OnClick(discoveries)
    equal(mainUi.page, "collection")
    runtime.WorldEvents.active = runningEvents
    -- The last bag worth having is in the bags: its title goes, not the list.
    local collection, activities = mainUi.collection, mainUi.core.activities
    local readActivities = rawget(activities, "snapshot")
    local bags, kept = {}, {}
    for _, special in ipairs(runtime.SpecialQuestData) do
        if special.kind == "bag" or special.kind == "toy" then
            bags[#bags + 1] = { special = special, state = "now" }
            kept[#kept + 1] = special.kind == "toy" and bags[#bags] or nil
        end
    end
    for _, rows in ipairs({ bags, kept }) do
        activities.snapshot = function()
            return { collection = rows }
        end
        collection:choose("todo")
        assert(shown(collection.listRows[1]) and not shown(collection.empty))
        local titles = {}
        for _, title in ipairs(collection.kindRows) do
            titles[#titles + 1] = shown(title) and title.name:GetText() or nil
        end
        table.sort(titles)
        local kindNames = runtime.L.specialKindNames
        equal(
            table.concat(titles, " "),
            rows == bags and kindNames.bag .. " " .. kindNames.toy or kindNames.toy
        )
    end
    activities.snapshot = readActivities
    collection:refresh(true)
    -- The search is one click away from every page; a result opens its page.
    mainUi.searchButton.scripts.OnClick(mainUi.searchButton)
    equal(mainUi.page, "search")
    assert(mainUi.searchButton.selected and not shown(mainUi.tabStrip))
    local search = mainUi.search
    search.field:SetText("maraudon")
    search:draw()
    equal(search.first.dungeon, "maraudon")
    search.field.scripts.OnEnterPressed(search.field)
    equal(mainUi.page, "activities")
    mainUi:navigate("search")
    -- A button never promises more rows than it opens.
    local searchFind = rawget(search.index, "find")
    search.index.find = function()
        local many = {}
        for index = 1, 70 do
            many[index] = { name = "Pagina " .. index, detail = "", page = "overview" }
        end
        local order = runtime.SearchIndex.kinds
        return { items = {}, recipes = {}, members = {}, pages = many, count = #many, order = order }
    end
    search:draw()
    local searchMore = search.sections.pages.more
    equal(searchMore:GetText(), runtime.L.searchFirst:format(60, 70))
    searchMore.scripts.OnClick(searchMore)
    equal(search.sections.pages.shown, 60)
    search.index.find = searchFind
    search.field:SetText("theradras")
    search:draw()
    search:choose(search.first)
    equal(mainUi.page, "dungeonLoot")
    equal(mainUi.dungeonLoot.source.name, "Princess Theradras")
    -- The board of the guild is a page for who leads it only.
    local policy = mainUi.core.policy
    local moderates = rawget(policy, "displayModerates")
    for _, leads in ipairs({ true, false }) do
        policy.displayModerates = function()
            return leads
        end
        mainUi:navigate("guildBoard")
        equal(mainUi.page, leads and "guildBoard" or "overview")
    end
    policy.displayModerates = moderates
    overview.scripts.OnClick(overview)
end
window:SetSize(width, height)
tick()
env.SlashCmdList.VIPERIUM("diagnosi")
assert(discovery.visible)
local ann = assert(findControl(runtime.L.announcements))
ann.scripts.OnClick(ann)
assert(shown(mainUi.announcements.compose))
local copies = assert(findControl(runtime.L.publicCopies))
copies.scripts.OnClick(copies)
assert(activeControl(runtime.L.relayRequest).visible)
local notices = assert(mainUi.tabs.notificationSettings)
local settings = env.ViperiumDB["local"]
local previousNotices = settings.notices[player.guid]
local at = env.GetServerTime()
settings.notices[player.guid] = {
    { key = "noticeChat", at = at }, -- Retired technical keys are not shown.
    { key = "noticeEvent", at = at },
    { key = "noticeEvent", at = at - 60, read = true },
    { key = "noticeOrder", at = at, guild = "Other guild" },
}
minimap.scripts.OnClick(minimap, "RightButton")
-- The inbox is a page of its own: no tab strip, no rail entry, and the
-- Impostazioni tab "Notifiche" holds only the options.
equal(mainUi.page, "notifications")
assert(not shown(mainUi.tabStrip) and not shown(notices))
assert(not mainUi.railItems.inbox)
local optionsLink = assert(mainUi.notifications.optionsButton)
optionsLink.scripts.OnClick(optionsLink)
equal(mainUi.page, "notificationSettings")
assert(shown(mainUi.tabStrip) and shown(notices) and notices.enabled == false)
assert(not shown(mainUi.notifications.list) and shown(mainUi.notificationSettings.settingsPanel))
minimap.scripts.OnClick(minimap, "RightButton")
equal(mainUi.page, "notifications")
-- The banner bell counts unread notices this guild can still open.
assert(shown(mainUi.noticeBadge))
equal(mainUi.noticeBadge.label.text, "1")
assert(mainUi.noticeButton.selected)
-- "Da leggere" is a tab beside "Tutte", with its count while there is any.
local noticeTabs = mainUi.notifications.tabs
equal(noticeTabs.selected, "all")
equal(noticeTabs.buttons.unread.text, runtime.L.noticeUnreadCount:format(1))
noticeTabs.buttons.unread.scripts.OnClick(noticeTabs.buttons.unread)
equal(noticeTabs.selected, "unread")
local markRead = assert(mainUi.notifications.markRead)
markRead.scripts.OnClick(markRead)
equal(noticeTabs.buttons.unread.text, runtime.L.noticeUnread)
equal(settings.notices[player.guid][2].read, true)
equal(settings.notices[player.guid][4].read, nil)
mainUi:refresh()
assert(not shown(mainUi.noticeBadge))
local emptyInbox = false
for _, widget in ipairs(widgets) do
    emptyInbox = emptyInbox or widget.text == runtime.L.noticeNoUnread and widget.visible
end
assert(emptyInbox)
do
    -- Only the read notices of this guild go; without any the button is off.
    local deleteRead = assert(findControl(runtime.L.noticeDeleteRead:format(2)))
    deleteRead.scripts.OnClick(deleteRead)
    equal(#settings.notices[player.guid], 1)
    equal(settings.notices[player.guid][1].guild, "Other guild")
    equal(deleteRead.text, runtime.L.noticeDeleteRead:format(0))
    equal(deleteRead.enabled, false)
end
do
    -- The notification preferences store per-category modes, a return to
    -- the tier default, toast position and duration.
    local inbox = assert(mainUi.notificationSettings)
    local function click(control)
        control.scripts.OnClick(control)
    end
    click(optionsLink)
    assert(shown(inbox.settingsPanel) and not shown(inbox.list))
    local quests
    for _, row in ipairs(inbox.preferences) do
        if row.category == "quests" then
            quests = row
        end
    end
    equal(quests.control.selected, "auto")
    click(quests.control.buttons.popup)
    equal(settings.noticePreferences.quests, "popup")
    equal(quests.control.selected, "popup")
    click(quests.control.buttons.auto)
    equal(settings.noticePreferences.quests, nil)
    equal(settings.noticePreferences.version, runtime.Notifications.version)
    -- The place and the size show at once on a sample notice. A choice from
    -- before 3.7 (bottom) still counts until another one is made.
    equal(inbox.position.control.selected, "left")
    settings.noticePreferences.bottom = true
    inbox:refresh()
    equal(inbox.position.control.selected, "bottom")
    -- A notice of the guild may be on screen, or waiting: the sample is alone.
    local open = true
    while open do
        open = false
        for _, card in ipairs(mainUi.toasts) do
            if card:IsShown() then
                open = true
                mainUi:closeNotice(card)
            end
        end
    end
    click(inbox.position.control.buttons.top)
    equal(settings.noticePreferences.place, "top")
    equal(settings.noticePreferences.bottom, nil)
    local sample = mainUi.toasts[1]
    assert(sample:IsShown() and sample.sample)
    equal(sample.title:GetText(), runtime.L.noticeSampleTitle)
    equal(sample.point[1], "TOP")
    click(inbox.scale.control.buttons[1.2])
    equal(settings.noticePreferences.scale, 1.2)
    assert(not (mainUi.toasts[2] and mainUi.toasts[2]:IsShown()), "one sample at a time")
    sample.close.scripts.OnClick()
    assert(not sample:IsShown())
    -- The notice sound is on by default; the race sounds keep what they were.
    assert(inbox.sound.control:GetChecked() and not inbox.raceSounds.control:GetChecked())
    settings.noticePreferences.place, settings.noticePreferences.scale = nil, nil
    equal(inbox.duration.control.selected, 5)
    click(inbox.duration.control.buttons[12])
    equal(settings.noticePreferences.duration, 12)
    equal(inbox.duration.control.selected, 12)
    settings.noticePreferences.duration = nil
    minimap.scripts.OnClick(minimap, "RightButton")
end
settings.notices[player.guid] = previousNotices
minimap.scripts.OnClick(minimap, "LeftButton")
equal(membersWindow.visible, false)
minimap.scripts.OnClick(minimap, "LeftButton")
equal(membersWindow.visible, true)
admin.scripts.OnClick(admin)

-- Another character becomes administrator: the page and its entry disappear.
runtime.administratorName = "Nessuno Fixture"
fire("GUILD_ROSTER_UPDATE")
world.now = world.now + 1
tick()
equal(admin.visible, false)
assert(not mainUi.admin.pane:IsShown())
env.SlashCmdList.VIPERIUM("") -- Close before checking default technical notices.
world.guildName = "Different Fixture"
fire("PLAYER_GUILD_UPDATE", "player")
tick()
env.SlashCmdList.VIPERIUM("diagnosi")
assert(table.concat(lines, "\n"):find(runtime.L.hashMismatch, 1, true))
env.SlashCmdList.VIPERIUM("")
local before = #frames
player.combat = false
fire("PLAYER_REGEN_ENABLED")
-- Suspended access goes to the technical log on Diagnostics, never to the
-- notification center (owner, 2026-12-21).
equal(#frames, before)
for _, entry in ipairs(settings.notices[player.guid]) do
    assert(entry.key ~= "noticeAccess")
end
local accessLogged
for _, entry in ipairs(runtime.TechnicalLog.list(settings, player.guid, env.GetServerTime())) do
    accessLogged = accessLogged or entry.kind == "access"
end
assert(accessLogged)
fire("PLAYER_GUILD_UPDATE", "player")

player.guild = nil
world.now = world.now + 12
tick()
world.now = world.now + 8
tick()
env.SlashCmdList.VIPERIUM("diagnosi")
assert(table.concat(lines, "\n"):find(runtime.L.noGuild, 1, true))
assert(detail.text:find(runtime.L.noGuild, 1, true))
equal(admin.visible, false)
equal(membersTab.visible, false)

equal(crafting.visible, false)
equal(upgrades.visible, false)
equal(recipeExchange.visible, false)
equal(calendarTab.visible, false)
equal(groupsTab.visible, false)
equal(competitionsTab.visible, false)
equal(tournamentsTab.visible, false)

world.guildName, player.guild = homeGuild, 17
local nativeLeader = world.players[6]
nativeLeader.order = 1
-- Release authority belongs to the administrator, here another member.
runtime.administratorName = nativeLeader.name
fire("PLAYER_GUILD_UPDATE", "player")
world.now = world.now + 2
tick()
do
    -- After a loading screen the client can name no guild for a moment: the open page waits and comes back.
    local page = mainUi.page
    mainUi:navigate("calendar")
    equal(mainUi.page, "calendar")
    player.guild = nil
    fire("PLAYER_ENTERING_WORLD")
    tick()
    equal(mainUi.page, "overview")
    player.guild = 17
    fire("PLAYER_GUILD_UPDATE", "player")
    world.now = world.now + 1
    tick()
    equal(mainUi.page, "calendar")
    -- Unless the player chooses Panoramica meanwhile.
    player.guild = nil
    fire("PLAYER_ENTERING_WORLD")
    tick()
    mainUi:navigate("overview")
    player.guild = 17
    fire("PLAYER_GUILD_UPDATE", "player")
    world.now = world.now + 1
    tick()
    equal(mainUi.page, "overview")
    mainUi:navigate(page)
end
local options = assert(settingsShortcut)
options.scripts.OnClick(options)
local changes
for _, widget in ipairs(widgets) do
    if widget.text == runtime.L.releaseShowChanges and shown(widget) then
        changes = widget.parent.control
    end
end
assert(changes and changes:GetChecked())
changes.scripts.OnClick(changes)
equal(settings.hideReleaseNotes, true)
assert(not activeControl(runtime.L.releaseWhatsNew))
do
    -- A size chosen in the options resizes the window and leaves the page up:
    -- its scroll frame is never anchored again after the build.
    local page = mainUi.options
    local reset = page.scroll.ClearAllPoints
    local oldWidth, oldHeight, saves = mainUi.preferredWidth, mainUi.preferredHeight, 0
    -- The mock UIParent has no center to save a position from.
    mainUi.saveBounds = function()
        saves = saves + 1
    end
    page.scroll.ClearAllPoints = function()
        error("the options scroll frame was anchored again")
    end
    for _, preset in ipairs({ "compact", "large", "normal" }) do
        local size = page.windowSize.buttons[preset]
        size.scripts.OnClick(size)
        page.scroll.scripts.OnSizeChanged(page.scroll, 600, 300)
        assert(mainUi.page == "options" and page.pane.visible and shown(changes))
        equal(page.windowSize.selected, preset)
    end
    equal(saves, 3)
    page.scroll.ClearAllPoints, mainUi.saveBounds = reset, nil
    mainUi.preferredWidth, mainUi.preferredHeight = oldWidth, oldHeight
    mainUi:applyWindowBounds()
end

do
    local savedDebugBuild = runtime.debugBuild
    local savedShowReport = runtime.DebugLog.showReport
    local savedAppend = runtime.RewardEquipmentView.appendEquipmentChecks
    local savedVersion = runtime.version
    local savedTree = runtime.privateCollaudoTree

    local ok, err = pcall(function()
        local character = "TestCharacter"
        local reports = {}
        local appendCalls = 0
        local profileCalls = 0

        local professions = {
            values = {
                { id = 165, rank = 205, maximum = 225 },
                { id = 393, rank = 0, maximum = 75 },
            },
            removed = {},
        }

        local core = {
            settings = {},
            identity = { key = "Guild" },
            character = character,
            verified = function()
                return true
            end,
            ready = function()
                return true
            end,
            platform = {
                api = {},
                inCombat = function()
                    return false
                end,
            },
            profiles = {
                localProfile = function(_, owner)
                    equal(owner, character)
                    profileCalls = profileCalls + 1
                    return { professions = professions }
                end,
            },
            activities = {
                professionOwner = character,
                professionRecipes = {
                    [165] = {
                        rank = 205,
                        maximum = 225,
                        recipes = {},
                    },
                },
            },
        }

        runtime.debugBuild = true
        local validTree = "0123456789abcdef0123456789abcdef01234567"
        runtime.version = "2.14.1"
        runtime.privateCollaudoTree = validTree

        runtime.RewardEquipmentView.appendEquipmentChecks = function(owner, reportLines)
            equal(owner, core)
            appendCalls = appendCalls + 1
            reportLines[#reportLines + 1] = "EQUIPMENT_MARKER"
        end

        runtime.DebugLog.showReport = function(report)
            reports[#reports + 1] = report
        end

        local ui = runtime.UI.new(core)
        ui:build()
        ui.page = "diagnostics"

        assert(ui.equipCheckButton, "buildSummary must create equipCheckButton")

        local button = ui.equipCheckButton
        local click = button.scripts and button.scripts.OnClick
        assert(type(click) == "function", "Missing real OnClick callback")

        appendCalls = 0
        profileCalls = 0
        reports = {}

        local function checkReport(index, skill, recipes, header)
            local marker = "\nEquipaggiamento · Per me\n"
            local boundary = assert(reports[index]:find(marker, 1, true))
            local expected = { "Equipaggiamento · Per me", "snapshot=not_captured" }
            for _, slot in ipairs({
                "HandsSlot",
                "BackSlot",
                "NeckSlot",
                "HeadSlot",
                "ShoulderSlot",
                "WristSlot",
                "ChestSlot",
                "WaistSlot",
                "LegsSlot",
                "FeetSlot",
                "Finger0Slot",
                "Finger1Slot",
                "Trinket0Slot",
                "Trinket1Slot",
                "MainHandSlot",
                "SecondaryHandSlot",
                "RangedSlot",
            }) do
                expected[#expected + 1] = "PM " .. slot .. " | not_captured"
            end
            -- Later lines add PROF-01, POINTS-01, BG-AUTO-01, WHEEL-01 and the
            -- farming and local test summaries; compare only the lines this
            -- check owns.
            local personal = reports[index]:sub(boundary + 1)
            local farming = assert(personal:find("\nFARMING | ", 1, true))
            assert(personal:find("\nCOLLAUDO_LOCALE | ", farming, true))
            equal(personal:sub(1, farming - 1), table.concat(expected, "\n"))
            local owned = {}
            for line in reports[index]:sub(1, boundary - 1):gmatch("[^\n]+") do
                if
                    not line:find("^PROF%-01 |")
                    and not line:find("^POINTS%-01 |")
                    and not line:find("^BG%-AUTO%-01 |")
                    and not line:find("^WHEEL%-01 |")
                then
                    owned[#owned + 1] = line
                end
            end
            equal(
                table.concat(owned, "\n"),
                table.concat({
                    header,
                    "EQUIPMENT_MARKER",
                    "PROF_SKILL 165 | " .. skill,
                    "PROF_SKILL 393 | rank=0 maximum=75",
                    "PROF_RECIPES 165 | " .. recipes,
                    "DUAL_SPEC | groups=unknown distinct=unknown active_read=not_read inactive_read=not_read "
                        .. "active_empty=unknown inactive_empty=unknown ranks=indeterminate active_unchanged=unknown "
                        .. "active_staged=unknown inactive_staged=unknown",
                }, "\n")
            )
        end

        click(button)
        equal(#reports, 1)
        equal(appendCalls, 1)
        equal(profileCalls, 1)
        checkReport(
            1,
            "rank=205 maximum=225",
            "OBSERVED_TRACE",
            "Diagnostica locale | Viperium 2.14.1 | Tree: " .. validTree
        )

        runtime.privateCollaudoTree = validTree:upper()

        core.activities.professionOwner = "OtherCharacter"

        click(button)
        equal(#reports, 2)
        equal(appendCalls, 2)
        equal(profileCalls, 2)
        checkReport(
            2,
            "rank=205 maximum=225",
            "UNTESTED",
            "Diagnostica locale | Viperium 2.14.1 | Tree: non disponibile"
        )

        runtime.privateCollaudoTree = nil
        runtime.version = string.rep("x", 33)

        core.activities.professionOwner = character
        professions.removed[165] = true

        click(button)
        equal(#reports, 3)
        equal(appendCalls, 3)
        equal(profileCalls, 3)
        checkReport(
            3,
            "UNLEARNED",
            "UNTESTED",
            "Diagnostica locale | Viperium ignota | Tree: non disponibile"
        )

        runtime.debugBuild = false

        click(button)
        equal(#reports, 3)
        equal(appendCalls, 3)
        equal(profileCalls, 3)
    end)

    runtime.debugBuild = savedDebugBuild
    runtime.DebugLog.showReport = savedShowReport
    runtime.RewardEquipmentView.appendEquipmentChecks = savedAppend

    runtime.version = savedVersion
    runtime.privateCollaudoTree = savedTree
    assert(ok, err)
end

do
    local noticeSettings, combat = {}, false
    local ui = runtime.UI.new({
        settings = noticeSettings,
        identity = { key = "Guild" },
        verified = function()
            return true
        end,
        ready = function()
            return true
        end,
        platform = {
            inCombat = function()
                return combat
            end,
            time = function() end,
        },
    })
    local function shownCards()
        local cards = {}
        for _, card in ipairs(ui.toasts) do
            if card:IsShown() then
                cards[#cards + 1] = card
            end
        end
        return cards
    end
    local function wait(card, seconds)
        card.scripts.OnUpdate(card, seconds)
    end
    -- An event that starts stays until it is closed; the next notice joins it.
    ui:notify("noticeCalendarStart", "Prova")
    local first = shownCards()[1]
    assert(first.pinned and first.left == nil)
    wait(first, 60)
    assert(first:IsShown())
    ui:notify("noticeCalendarEnd", "Prova")
    equal(#shownCards(), 2)
    -- Calendar cards carry their importance; only a start event is important.
    equal(
        shownCards()[2].kicker:GetText(),
        runtime.L.noticeCategories.calendar .. " · " .. runtime.L.noticeInformational
    )
    equal(shownCards()[2].detail:GetText(), "Prova")
    -- Three at most: the fourth waits for room.
    ui:notify("noticeOrder")
    ui:notify("noticeCompatibleOrder")
    equal(#shownCards(), 3)
    equal(#ui.pendingNotices, 1)
    first.close.scripts.OnClick()
    equal(#shownCards(), 3)
    equal(#ui.pendingNotices, 0)
    equal(first.title:GetText(), runtime.L.noticeCardTitles.noticeCompatibleOrder)
    ui:hideNotices()
    equal(#shownCards(), 0)
    -- The time runs out, and stops under the pointer.
    noticeSettings.noticePreferences = { version = 2, duration = 12, eventPersistent = false }
    ui:notify("noticeCalendarStart", "Prova")
    local card = shownCards()[1]
    equal(card.left, 12)
    card.IsMouseOver = function()
        return true
    end
    wait(card, 20)
    assert(card:IsShown())
    card.IsMouseOver = nil
    wait(card, 12)
    assert(not card:IsShown())
    -- Points of the same race add up on one card.
    ui:notify("noticeCompetitionPoints", "Gara", 10)
    ui:notify("noticeCompetitionPoints", "Gara", 5)
    equal(#shownCards(), 1)
    equal(shownCards()[1].title:GetText(), runtime.L.noticeCompetitionPoints:format(15))
    ui:hideNotices()
    -- Low priority stays in the center; explicit "off" or "center" never pops.
    ui:notify("noticeEvent")
    noticeSettings.noticePreferences.orders = "center"
    ui:notify("noticeOrder")
    equal(#shownCards(), 0)
    -- Notices deferred during combat are dropped once read in the center.
    noticeSettings.noticePreferences.events = "popup"
    combat = true
    local read, unread = { key = "noticeEvent", read = true }, { key = "noticeEvent" }
    ui:notify("noticeEvent", nil, nil, read)
    ui:notify("noticeEvent", nil, nil, unread)
    equal(#ui.pendingNotices, 2)
    equal(#shownCards(), 0)
    combat = false
    ui:combatEnded()
    equal(#shownCards(), 1)
    equal(shownCards()[1].title:GetText(), runtime.L.noticeCardTitles.noticeEvent)
    equal(#ui.pendingNotices, 0)
    ui:hideNotices()
    -- In a long fight an important notice is not pushed out by small ones, and the points add up.
    combat = true
    ui:notify("noticeCalendar15", "Prova")
    for _ = 1, 8 do
        ui:notify("noticeCompetitionPoints", "Gara", 10)
    end
    equal(#ui.pendingNotices, 2)
    equal(ui.pendingNotices[2].points, 80)
    for _ = 1, 6 do
        ui:notify("noticeEvent", nil, nil, { key = "noticeEvent" })
    end
    equal(#ui.pendingNotices, 5)
    equal(ui.pendingNotices[1].key, "noticeCalendar15")
    combat = false
    ui:combatEnded()
    equal(shownCards()[1].detail:GetText(), "Prova")
    ui:hideNotices()
end

local major, minor, patch = runtime.version:match("^(%d+)%.(%d+)%.(%d+)$")
local newer = ("%s.%s.%d"):format(major, minor, tonumber(patch) + 1)
fire(
    "CHAT_MSG_ADDON",
    runtime.Release.prefix,
    ("V2|P|%s|%s|50|1"):format(newer, runtime.minimumVersion),
    "GUILD",
    nativeLeader.name
)
tick()
local availability = runtime.L.releaseUpdate:format(newer, runtime.version)
assert(lines[#lines]:find(availability, 1, true))
local outputCount = #lines
tick()
equal(#lines, outputCount)
local cachedCommand = env.SlashCmdList.VIPERIUM
env.hash_SlashCmdList = { ["/VM"] = cachedCommand }
fire(
    "CHAT_MSG_ADDON",
    runtime.Release.prefix,
    ("V2|P|%s|%s|51|1"):format(newer, newer),
    "GUILD",
    nativeLeader.name
)
assert(runtime.releaseBlocked)
assert(lines[#lines]:find(runtime.L.releaseBlocked:format(runtime.version, newer), 1, true))
equal(minimap.visible, false)
equal(env.SlashCmdList.VIPERIUM, nil)
equal(env.SlashCmdList.VIPERIUMLOG, nil)
equal(env.hash_SlashCmdList["/VM"], nil)
cachedCommand("")
tick()
equal(minimap.visible, false)
-- A highlight texture draws above the text of its button: an opaque one hides
-- the label and icon on hover.
for _, widget in ipairs(widgets) do
    if widget.layer == "HIGHLIGHT" and widget.color then
        assert((widget.color[4] or 1) <= 0.5, "opaque highlight texture")
    end
end
