local addon, World, files, equal = ...

local widgets = {}
local function makeWidget()
    local widget = { events = {}, scripts = {}, visible = true }
    local setters = {
        "SetSize",
        "SetPoint",
        "SetFrameStrata",
        "SetClampedToScreen",
        "SetMovable",
        "SetResizable",
        "SetResizeBounds",
        "SetBackdrop",
        "SetBackdropColor",
        "SetBackdropBorderColor",
        "SetHeight",
        "SetWidth",
        "SetWordWrap",
        "SetAllPoints",
        "SetColorTexture",
        "EnableMouse",
        "RegisterForDrag",
        "SetJustifyH",
        "SetJustifyV",
        "SetSpacing",
        "SetNormalTexture",
        "SetHighlightTexture",
    }
    for _, method in ipairs(setters) do
        widget[method] = function() end
    end
    widgets[#widgets + 1] = widget
    widget.SetEnabled = function(self, enabled)
        self.enabled = enabled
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
    widget.IsShown = function(self)
        return self.visible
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
    widget.GetText = function(self)
        return self.text
    end
    widget.SetText = function(self, value)
        assert(type(value) == "string")
        self.text = value
    end
    widget.CreateTexture = makeWidget
    widget.CreateFontString = makeWidget
    return widget
end

local world = World.new()
local player = world:player("Leader", 1)
player.presence = 1
for i = 1, 11 do
    local tester = world:player(("Tester%02d Fixture"):format(i), 6)
    tester.presence, tester.lastOnlineYear, tester.lastOnlineHour = 3, 0, i
end
local env = world:api(player)
setmetatable(env, { __index = _G })
env._G = env
env.SlashCmdList = {}
env.UIParent = makeWidget()
env.Minimap = makeWidget()
env.GameTooltip = makeWidget()
local frames, lines, tick = {}, {}
env.CreateFrame = function()
    local frame = makeWidget()
    frames[#frames + 1] = frame
    return frame
end
env.C_Timer = {
    NewTicker = function(_, fn)
        tick = fn
    end,
    After = function() end,
}
env.print = function(line)
    lines[#lines + 1] = line
end

local runtime = {}
for _, file in ipairs(files) do
    local chunk = assert(loadfile("Viperium/" .. file))
    setfenv(chunk, env)("Viperium", runtime)
    if file == "Base.lua" then
        runtime.configuredGuildHash = addon.Auth.nameDigest(world.guildName)
    end
end
local root = frames[1]
local function fire(event, ...)
    assert(root.events[event])
    root.scripts.OnEvent(root, event, ...)
end
fire("ADDON_LOADED", "Viperium")
equal(env.SLASH_VIPERIUM1, "/viperium")
equal(env.SLASH_VIPERIUM2, "/vm")
env.ViperiumDB["local"].guildHash = string.rep("a", 64)
player.combat, player.registerCode = true, 2
fire("PLAYER_ENTERING_WORLD")
world.now = 1
tick()
equal(env.ViperiumDB.schemaVersion, addon.Store.schema)
env.SlashCmdList.VIPERIUM("diagnosi")
assert(table.concat(lines, "\n"):find("71139", 1, true))
assert(not table.concat(lines, "\n"):find(world.guildName, 1, true))
assert(table.concat(lines, "\n"):find(runtime.L.status:format(runtime.L.authorized), 1, true))
env.SlashCmdList.VIPERIUM("autorizza " .. string.rep("b", 64))
assert(lines[#lines]:find(runtime.L.hashConfigured, 1, true))
equal(env.ViperiumDB["local"].guildHash, string.rep("a", 64))
local admin, action, adminStatus, membersTab, nextPage
for _, widget in ipairs(widgets) do
    if widget.text == runtime.L.administration then
        admin = widget
    elseif widget.text == runtime.L.discover then
        action = widget
    elseif widget.text == runtime.L.adminCheckingRoster then
        adminStatus = widget
    elseif widget.text == runtime.L.members then
        membersTab = widget
    elseif widget.text == runtime.L.membersNext then
        nextPage = widget
    end
end
assert(admin and admin.visible and admin.enabled)
assert(action)
assert(membersTab and membersTab.visible and membersTab.enabled)
membersTab.scripts.OnClick(membersTab)
assert(nextPage and nextPage.visible and nextPage.enabled)
local cell
local singular, plural = false, false
for _, widget in ipairs(widgets) do
    if widget.text == player.name then
        cell = widget
    elseif widget.text == "Offline da 1 ora" then
        singular = true
    elseif widget.text == "Offline da 2 ore" then
        plural = true
    end
end
assert(cell and singular and plural)
nextPage.scripts.OnClick(nextPage)
equal(cell.text, "Tester10 Fixture")
assert(not nextPage.enabled)
admin.scripts.OnClick(admin)
assert(not action.visible)
local automatic = false
for _, widget in ipairs(widgets) do
    if widget.text and widget.text:find(runtime.L.rankMappingAutomatic, 1, true) then
        automatic = true
    end
end
assert(automatic)
env.SlashCmdList.VIPERIUM("rango 6 0")
equal(action.text, runtime.L.defaultRanks)
assert(action.visible and action.enabled)
assert(adminStatus and not adminStatus.visible)
local detail
for _, widget in ipairs(widgets) do
    if widget.text and widget.text:find(runtime.L.mapCommand, 1, true) then
        detail = widget
    end
end
assert(detail)
local previouslyShown = detail.text
fire("GUILD_ROSTER_UPDATE")
world.now = 1.5
tick()
assert(admin.visible and not admin.enabled)
assert(action.visible and not action.enabled)
assert(adminStatus.visible)
equal(detail.text, previouslyShown)
env.SlashCmdList.VIPERIUM("permesso eventi 5")
assert(lines[#lines]:find(runtime.L.policyInvalid, 1, true))
world.now = 2
tick()
assert(admin.visible and action.visible and action.enabled)
assert(not adminStatus.visible)
equal(detail.text, previouslyShown)
equal(action.text, runtime.L.defaultRanks)

player.order = 6
fire("GUILD_ROSTER_UPDATE")
world.now = 3
tick()
equal(admin.visible, false)
assert(detail.text ~= previouslyShown)
env.SlashCmdList.VIPERIUM("") -- Close before the existing toast check.
world.guildName = "Different Fixture"
fire("PLAYER_GUILD_UPDATE", "player")
tick()
env.SlashCmdList.VIPERIUM("diagnosi")
assert(table.concat(lines, "\n"):find(runtime.L.hashMismatch, 1, true))
env.SlashCmdList.VIPERIUM("")
local before = #frames
player.combat = false
fire("PLAYER_REGEN_ENABLED")
assert(#frames > before) -- Deferred toast is constructed only after combat.
fire("PLAYER_GUILD_UPDATE", "player")

player.guild = nil
world.now = 20
tick()
world.now = 28
tick()
env.SlashCmdList.VIPERIUM("diagnosi")
assert(table.concat(lines, "\n"):find(runtime.L.noGuild, 1, true))
assert(detail.text:find(runtime.L.noGuild, 1, true))
equal(admin.visible, false)
equal(membersTab.visible, false)
