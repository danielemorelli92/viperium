local _, addon = ...
local L, Theme = addon.L, addon.Theme

-- "Guida" on the details of a quest that Viperium has a guide for: a class
-- quest or a quest of a dungeon. It stands on the client's quest details and,
-- when World of Tools shows its own on its map, on those: that addon offers
-- other addons the open quest and a corner of the page (WorldOfToolsAPI,
-- version 1, seen from 1.3.9 to 1.4.2). Without it only the client's page has the button.
local Button = {}
addon.QuestGuideButton = Button

local SIZE = 26

--- Where the guide of a quest is: the page and what to open there, or nil.
function Button.target(core, id)
    if not addon.Profile.id(id) or not core:ready() then
        return nil
    end
    local roster = core.roster
    local member = roster and roster.members and roster.members[core.character]
    if
        member
        and addon.pageAvailable("classGuide")
        and addon.ClassGuideQuests.find(member.classID, member.raceID, id)
    then
        return "classGuide", id
    end
    local quest = addon.DungeonCatalogue.quest(id)
    if quest and quest.dungeons[1] and addon.pageAvailable("dungeonGuide") then
        return "dungeonGuide", { key = quest.dungeons[1] }
    end
end

local function create(self, parent)
    local control = Theme.iconButton(parent, "classGuide", L.questGuideOpen, SIZE, function()
        self:open()
    end)
    control:Hide()
    return control
end

function Button:open()
    local page, target = Button.target(self.ui.core, self.quest)
    if page then
        self.ui:show()
        self.ui:navigate(page, nil, target)
    end
end

-- The client's details: the button in their upper right corner.
function Button:native(id)
    local map = self.api.QuestMapFrame
    local details = type(map) == "table" and map.DetailsFrame
    if type(details) ~= "table" then
        return
    end
    local shown = Button.target(self.ui.core, id) ~= nil
    if shown and not self.nativeButton then
        -- Made outside and put there after: the client's gamepad code follows
        -- every CreateFrame inside its own windows.
        self.nativeButton = create(self, self.api.UIParent)
        self.nativeButton:SetParent(details)
        self.nativeButton:SetPoint("TOPRIGHT", details, "TOPRIGHT", -8, -8)
        self.nativeButton:SetFrameLevel(details:GetFrameLevel() + 20)
    end
    self.quest = id
    if self.nativeButton then
        self.nativeButton:SetShown(shown)
    end
end

-- World of Tools' details. Its corner is asked for only when there is
-- something to put in it, because from then on its page leaves room for it.
function Button:worldOfTools(id)
    local shown = Button.target(self.ui.core, id) ~= nil
    if shown then
        local corner = self.ui.core.platform:read(self.api.WorldOfToolsAPI.QuestDetailCorner)
        if type(corner) ~= "table" then
            return
        end
        self.cornerButton = self.cornerButton or create(self, corner)
        self.cornerButton:SetParent(corner)
        self.cornerButton:ClearAllPoints()
        self.cornerButton:SetPoint("CENTER", corner, "CENTER")
    end
    self.quest = id
    if self.cornerButton then
        self.cornerButton:SetShown(shown)
    end
end

--- Connects both pages once; what is missing is left out.
function Button.attach(ui)
    local platform = ui.core.platform
    local api = platform.api
    local self = setmetatable({ ui = ui, api = api }, { __index = Button })
    -- The client's gamepad navigation reads every button inside its windows.
    if addon.GameWindows.gamepad(platform) then
        return self
    end
    if type(api.hooksecurefunc) == "function" and type(api.QuestMapFrame_ShowQuestDetails) == "function" then
        platform:read(api.hooksecurefunc, "QuestMapFrame_ShowQuestDetails", function(id)
            if not addon.releaseBlocked then
                self:native(platform:plain(id))
            end
        end)
    end
    local shared = api.WorldOfToolsAPI
    if
        type(shared) == "table"
        and shared.version == 1
        and type(shared.On) == "function"
        and type(shared.QuestDetailCorner) == "function"
    then
        platform:read(shared.On, "QuestDetailChanged", function(id)
            if not addon.releaseBlocked then
                self:worldOfTools(platform:plain(id))
            end
        end)
    end
    return self
end
