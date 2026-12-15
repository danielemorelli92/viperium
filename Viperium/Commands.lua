local _, addon = ...
local L = addon.L
local commands = L.commands
local printLine = addon.Widgets.printLine
local Commands = {}
addon.Commands = Commands

function Commands.run(self, input)
    local command, args = addon.trim(input):match("^(%S+)%s*(.*)$")
    command = command and addon.asciiLower(command)
    local core, status = self.core
    if not command then
        self:toggle()
    elseif command == "log" and addon.DebugLog then
        addon.DebugLog.command(args)
    elseif command == commands.liveChecks and addon.LiveChecks then
        local verb, name = args:match("^(%S+)%s*(.*)$")
        if core.liveCheckShare and verb == commands.liveChecksObserve then
            status = core.liveCheckShare:request(name, true)
        elseif core.liveCheckShare and verb == commands.liveChecksRead then
            status = core.liveCheckShare:request(name)
        else
            local network = args == commands.liveChecksNetwork
            local extended = args == commands.liveChecksExtended
            local fresh = args == commands.liveChecksRestart
            status = addon.LiveChecks.open(core, network or extended or fresh, network, extended, fresh)
        end
    elseif command == commands.diagnostics and args == "equip" then
        if
            self.page == "rewardEquipment"
            and self.rewardEquipment
            and self.frame
            and self.frame:IsShown()
        then
            printLine(self.rewardEquipment:diagnose())
        else
            printLine(L.rewardDiagnosisOpenSlot)
        end
    elseif command == commands.diagnostics then
        self.page = "diagnostics"
        self:show()
        for _, line in ipairs(core:report()) do
            printLine(line)
        end
    elseif command == commands.hash then
        local digest = core:hash()
        printLine(digest and L.hashOutput:format(digest) or L.hashHelp)
    elseif command == commands.authorize then
        status = core:setHash(args)
    elseif command == commands.discover then
        status = core:discover()
    elseif command == commands.mapRank then
        local role, order = args:match("^(%d+)%s+(%d+)$")
        status = core.policy:mapRank(tonumber(role), tonumber(order))
    elseif command == commands.delegate then
        status = core.policy:delegate(args)
    elseif command == commands.capability then
        local token, level = args:match("^([a-z]+)%s+(%d+)$")
        status = "policyInvalid"
        for key, localized in pairs(L.capabilityCodes) do
            if localized == token then
                status = core.policy:changeCapability(key, tonumber(level))
                break
            end
        end
    else
        status = "help"
    end
    if status then
        printLine(L[status])
    end
    self:refresh()
end
