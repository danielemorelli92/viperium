local addon, World, files, equal = ...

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
        "SetAllPoints",
        "SetColorTexture",
        "EnableMouse",
        "RegisterForDrag",
        "SetJustifyH",
        "SetJustifyV",
        "SetSpacing",
        "SetNormalTexture",
        "SetHighlightTexture",
        "SetEnabled",
    }
    for _, method in ipairs(setters) do
        widget[method] = function() end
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
end
local root = frames[1]
local function fire(event, ...)
    assert(root.events[event])
    root.scripts.OnEvent(root, event, ...)
end
fire("ADDON_LOADED", "Viperium")
fire("PLAYER_ENTERING_WORLD")
world.now = 1
tick()
equal(env.ViperiumDB.schemaVersion, addon.Store.schema)
env.SlashCmdList.VIPERIUM("diagnosi")
assert(table.concat(lines, "\n"):find("71139", 1, true))
assert(not table.concat(lines, "\n"):find(world.guildName, 1, true))
env.SlashCmdList.VIPERIUM("autorizza " .. addon.Auth.nameDigest(world.guildName))
player.combat, player.registerCode = true, 2
tick()
env.SlashCmdList.VIPERIUM("")
local before = #frames
player.combat = false
fire("PLAYER_REGEN_ENABLED")
assert(#frames > before) -- Deferred toast is constructed only after combat.
fire("PLAYER_GUILD_UPDATE", "player")
