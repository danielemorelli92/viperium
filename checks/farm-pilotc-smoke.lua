local source = assert(arg[1])
local toc = assert(io.open(source .. "/Viperium.toc", "r"))
local addon = {}
local registered, frames = {}, {}
local outbound, inbound, ticks = 0, 0, 0
local function forbidden()
    outbound = outbound + 1
    error("PilotC attempted to use addon chat")
end
C_ChatInfo = {
    RegisterAddonMessagePrefix = forbidden,
    SendAddonMessage = forbidden,
    SendAddonMessageLogged = forbidden,
}
RegisterAddonMessagePrefix, SendAddonMessage = forbidden, forbidden
function CreateFrame()
    local frame = { scripts = {} }
    frames[#frames + 1] = frame
    function frame:RegisterEvent(event) registered[event] = true end
    function frame:RegisterUnitEvent(event) registered[event] = true end
    function frame:UnregisterEvent(event) registered[event] = nil end
    function frame:SetScript(event, callback) self.scripts[event] = callback end
    return frame
end
WOW_PROJECT_ID = 18
function GetBuildInfo() return "1.60.1", "71542", "Dec 19 2026", 16001 end
function GetTime() return 100 + ticks end
function GetServerTime() return 1800000000 + ticks end
function IsInGuild() return false end
SlashCmdList = {}
local ticker
C_Timer = { NewTicker = function(_, callback) ticker = callback; return {} end }
ViperiumDB = { untouched = true }
ViperiumDBPilotC = {schemaVersion = 2, ["local"] = { sentinel = "private" }, guilds = {}}

local savedVariables, mainFrame
for line in toc:lines() do
    savedVariables = line:match("^## SavedVariables: (.+)$") or savedVariables
    if line:match("^[%w_]+%.lua$") then
        local nextFrame = #frames + 1
        assert(loadfile(source .. "/" .. line))("Viperium", addon)
        if line == "Main.lua" then mainFrame = frames[nextFrame] end
    end
end
toc:close()
assert(savedVariables == "ViperiumDBPilotC, ViperiumDebugLogPilotC, ViperiumTestReportPilotC")
assert(not registered.CHAT_MSG_ADDON and not registered.CHAT_MSG_ADDON_LOGGED)

-- Main and Core are real. The window itself is inert because the separate
-- Professioni fixture drives its normal entry point with simulated frames.
local core
addon.UI.new = function(instance)
    core = instance
    local function noop() end
    return { attachMinimap = noop, releaseNotices = noop, refresh = noop }
end
addon.Core.receive = function()
    inbound = inbound + 1
    error("PilotC dispatched an incoming addon packet")
end
local main = assert(mainFrame.scripts.OnEvent)
main(mainFrame, "ADDON_LOADED", "Viperium")
assert(core and core.db == ViperiumDBPilotC and ViperiumDBPilotC["local"].sentinel == "private")
assert(ViperiumDB.untouched and not registered.CHAT_MSG_ADDON and not registered.CHAT_MSG_ADDON_LOGGED)
local bestMap, locationReads = 1411, 0
C_Map = {GetBestMapForUnit = function(unit)
    assert(unit == "player")
    locationReads = locationReads + 1
    return bestMap
end}
main(mainFrame, "PLAYER_ENTERING_WORLD")
assert(core.farmLocalMap == 1411 and locationReads == 1)
bestMap = 1412
assert(registered.ZONE_CHANGED_NEW_AREA)
main(mainFrame, "ZONE_CHANGED_NEW_AREA")
assert(core.farmLocalMap == 1412 and locationReads == 2)
local player = "Player-1-AAAA"
local identity = {kind = "guild", guid = player, region = 1, key = "1:1", name = "Synthetic guild"}
-- Supply synthetic authorization and roster inputs so Core reaches its real
-- prefix gate rather than passing solely because the player is unguilded.
addon.Auth.evaluate = function(observed)
    assert(observed == identity)
    return "authorized"
end
addon.RosterReader.read = function(_, observed)
    assert(observed == identity)
    return {members = {[player] = {name = "Player", rankIndex = 0}}, master = player, byClubMember = {}}
end
function core.platform:identity() return identity end
function core.platform:matches(observed) return observed == identity end
for i = 1, 3 do ticks = i; ticker() end
assert(locationReads == 2)
assert(core:ready() and core.registered == false and not core.sync)
assert(core:sendAddon("smoke") == "dropped")
for _, event in ipairs({"CHAT_MSG_ADDON", "CHAT_MSG_ADDON_LOGGED"}) do
    main(mainFrame, event, addon.prefix, "smoke", "GUILD", "Other")
end
assert(core.platform:register(addon.prefix) == false)
assert(core.platform:send("smoke", "GUILD", nil, addon.prefix) == "failed")
assert(outbound == 0 and inbound == 0)
print("PASS PilotC TOC/startup/ticks: isolated saved state; zero prefix registrations, sends or receive dispatches")
