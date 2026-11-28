local name, addon = ...
local frame = CreateFrame("Frame")
local platform = addon.Platform.new(_G)
local core, ui, private

local memberEvents = {
    CLUB_MEMBER_ADDED = true,
    CLUB_MEMBER_REMOVED = true,
    CLUB_MEMBER_ROLE_UPDATED = true,
    CLUB_MEMBER_UPDATED = true,
    CLUB_MEMBERS_UPDATED = true,
    CLUB_SELF_MEMBER_ROLE_UPDATED = true,
}

local clubEvents = { CLUB_ADDED = true, CLUB_REMOVED = true, CLUB_UPDATED = true }
local talentEvents = {
    ACTIVE_TALENT_GROUP_CHANGED = true,
    PLAYER_TALENT_UPDATE = true,
    TRAIT_CONFIG_UPDATED = true,
    TRAIT_TREE_CHANGED = true,
}
local events = {
    "ADDON_LOADED",
    "PLAYER_ENTERING_WORLD",
    "PLAYER_GUILD_UPDATE",
    "GUILD_ROSTER_UPDATE",
    "INITIAL_CLUBS_LOADED",
    "CHAT_MSG_ADDON",
    "PLAYER_REGEN_ENABLED",
    "PLAYER_EQUIPMENT_CHANGED",
    "GET_ITEM_INFO_RECEIVED",
    "PLAYER_LEVEL_UP",
    "SKILL_LINES_CHANGED",
    "TRADE_SKILL_LIST_UPDATE",
    "TRADE_SKILL_SHOW",
    "TRADE_SKILL_CLOSE",
    "TRADE_SKILL_DATA_SOURCE_CHANGED",
    "NEW_RECIPE_LEARNED",
    "BAG_UPDATE_DELAYED",
    "BANKFRAME_OPENED",
    "BANKFRAME_CLOSED",
    "PLAYERBANKSLOTS_CHANGED",
    "TIME_PLAYED_MSG",
    "PLAYER_LOGOUT",
}
for event in pairs(memberEvents) do
    events[#events + 1] = event
end
for event in pairs(clubEvents) do
    events[#events + 1] = event
end
for event in pairs(talentEvents) do
    events[#events + 1] = event
end
for _, event in ipairs(events) do
    frame:RegisterEvent(event)
end

frame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= name then
            return
        end
        frame:UnregisterEvent("ADDON_LOADED")
        core = addon.Core.new(platform, _G.ViperiumDB)
        if core.db then
            _G.ViperiumDB = core.db
        end
        ui = addon.UI.new(core)
        private = addon.Private.new(platform, core.settings)
        _G.SLASH_VIPERIUM1 = "/viperium"
        _G.SLASH_VIPERIUM2 = "/vm"
        SlashCmdList.VIPERIUM = function(input)
            ui:command(input)
        end
        if type(C_Timer) == "table" and type(C_Timer.NewTicker) == "function" then
            C_Timer.NewTicker(0.5, function()
                core:tick()
                private:tick()
                ui:refresh()
            end)
        elseif core.db then
            core.reason = "clockUnavailable"
        end
    elseif core then
        if event == "PLAYER_ENTERING_WORLD" then
            core:enter()
            private:enter()
            if core.build.project == addon.project then
                ui:attachMinimap()
            end
        elseif event == "PLAYER_LOGOUT" then
            core:recordLogout()
            private:checkpoint(platform:time())
        elseif event == "TIME_PLAYED_MSG" then
            local total, level = ...
            private:played(platform:plain(total), platform:plain(level))
        elseif event == "BANKFRAME_OPENED" or event == "BANKFRAME_CLOSED" then
            private:bank(event == "BANKFRAME_OPENED")
        elseif event == "PLAYERBANKSLOTS_CHANGED" then
            private:dirty("bank")
        elseif event == "BAG_UPDATE_DELAYED" then
            private:dirty("bags")
            private:dirty("bank")
        elseif event == "CHAT_MSG_ADDON" then
            local prefix, message, channel, sender = ...
            core:receive(
                platform:plain(prefix),
                platform:plain(message),
                platform:plain(channel),
                platform:plain(sender)
            )
        elseif event == "PLAYER_EQUIPMENT_CHANGED" then
            core:markProfileDirty("equipment")
        elseif event == "GET_ITEM_INFO_RECEIVED" then
            local id, success = ...
            if platform:plain(success) == true then
                core:itemInfoUpdated(platform:plain(id))
            end
        elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_CLOSE" then
            core:setRecipePane(event == "TRADE_SKILL_SHOW")
        elseif event == "SKILL_LINES_CHANGED" then
            core:markProfileDirty("professions")
            core:markProfileDirty("combat")
        elseif
            event == "TRADE_SKILL_LIST_UPDATE"
            or event == "TRADE_SKILL_DATA_SOURCE_CHANGED"
            or event == "NEW_RECIPE_LEARNED"
        then
            core:markProfileDirty("professions")
            if core.recipePaneOpen then
                core:markProfileDirty("recipes")
            end
        elseif talentEvents[event] then
            core:markProfileDirty("talents")
            core:markProfileDirty("combat")
        elseif event == "PLAYER_REGEN_ENABLED" then
            ui:combatEnded()
        elseif event == "PLAYER_GUILD_UPDATE" then
            local unit = platform:plain(...)
            if unit == "player" or unit == nil then
                core:invalidate(true)
            end
        elseif event == "INITIAL_CLUBS_LOADED" then
            core:invalidate(true)
        elseif event == "GUILD_ROSTER_UPDATE" or event == "PLAYER_LEVEL_UP" then
            if event == "PLAYER_LEVEL_UP" then
                core:markProfileDirty("talents")
                core:markProfileDirty("combat")
            end
            core:invalidate(false)
        elseif memberEvents[event] or clubEvents[event] then
            local clubId = platform:plain(...)
            if core.identity and core.identity.clubId == clubId then
                if event == "CLUB_MEMBER_REMOVED" then
                    core:forgetRosterMember(platform:plain(select(2, ...)))
                end
                core:invalidate(clubEvents[event] == true)
            elseif clubEvents[event] and core.state ~= "authorized" then
                core:invalidate(true)
            end
        end
    end
end)
