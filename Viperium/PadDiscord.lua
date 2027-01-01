local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Parts, Mouse = addon.PadParts, addon.DiscordView
local colors, display, words = Theme.colors, Widgets.display, L.padDiscord

-- Discord e Telegram with the joystick: who is on Discord, each with who they are in
-- the guild, and the two channels with the code to frame with the phone in place of the
-- address to copy. The lists are of PadList.lua, turned by LT and RT.
local View = {}
View.__index = View
addon.PadDiscord = View

-- The side of a square of the code, the same of the window of the link.
local MODULE = 6

function View.new(core, frame, heading, openLink, manages, openMember)
    local pane = Parts.pane(frame, heading)
    local self = setmetatable({
        core = core,
        frame = frame,
        pane = pane,
        signed = true,
        openLink = openLink,
        manages = manages,
        openMember = openMember,
        subject = { file = addon.Art.picture("GuildFire") },
        does = {},
    }, View)
    self.list = addon.PadList.new(core, pane, function(key)
        self.listed = key
        self:refresh()
    end)
    return self
end

-- The code of the channel in its sheet, or none.
function View:showCode(link)
    local front = self.list.sheet.front
    if link then
        self.plate = addon.LinkWindow.drawCode(front, self.plate, link, MODULE)
        if self.plate then
            self.plate:ClearAllPoints()
            self.plate:SetPoint("BOTTOM", 0, 52)
            Theme.font(self.plate.words, "padHead")
        end
    elseif self.plate then
        self.plate:Hide()
    end
end

function View:personEntry(name, channel)
    local core = self.core
    local member = core.discord:member(name, nil, self.holders)
    local color = member and Theme.classColor(member.classID) or colors.text
    local inGame = member and member.presence == "memberStatusOnline"
    local who = member and display(member.target or "")
    return {
        name = display(name),
        color = color,
        text = channel and display(channel) or L.discordOthers,
        value = who,
        classID = member and member.classID,
        online = inGame,
        icon = not member and "members" or nil,
        verb = member and L.padMembers.profile or nil,
        open = member and function()
            self.openMember(member.guid)
        end or nil,
        primary = inGame and member.guid ~= core.character and addon.GroupParts.canWhisper(core) and {
            L.profileContact,
            function()
                addon.GroupParts.whisper(core, member)
            end,
        } or nil,
        sheet = function()
            self:showCode(nil)
            return {
                title = display(name),
                color = member and color or nil,
                text = member and addon.ProfileView.memberStatus(member) or "",
                subject = self.subject,
                note = not member and words.unknown or nil,
                facts = {
                    { words.channel, channel and display(channel) or L.discordOthers },
                    who and { words.member, who } or nil,
                },
            }
        end,
    }
end

function View:channelEntry(channel, link)
    return {
        key = "channel:" .. channel,
        channel = channel,
        name = L.guildLinkNames[channel],
        text = link and L.guildLinkUses[channel] or words.none,
        icon = channel == "D" and "groups" or "announcements",
        sheet = function()
            self:showCode(link)
            return {
                title = L.guildLinkTitles[channel],
                subject = self.subject,
                note = link and L.guildLinkUses[channel] or L.guildLinkMissing,
            }
        end,
    }
end

-- The name of the player on Discord, or how to have it.
function View:ownEntry()
    local service = self.core.discord
    local own = service:ownName() or ""
    local other = service.refused and service:takenBy(service.refused)
    local status = own ~= "" and L.discordNameApp or L.discordNameHint
    if other then
        status = L.discordNameAppTaken:format(display(service.refused), display(other.target or ""))
    end
    return {
        key = "own",
        extra = true,
        name = words.own,
        text = own ~= "" and display(own) or L.discordNameNone,
        icon = "members",
        sheet = function()
            self:showCode(nil)
            return {
                title = own ~= "" and display(own) or words.own,
                text = own ~= "" and words.own or L.discordNameNone,
                subject = self.subject,
                note = status,
            }
        end,
    }
end

function View:refresh()
    local core, service = self.core, self.core.discord
    local at = core.platform:serverTime()
    local ready = at and core:verified()
    if ready then
        service:touch()
    end
    local presence = ready and service:presence(at) or nil
    local people, channel = {}, nil
    self.holders = presence and service:holders() or nil
    for _, line in ipairs(Mouse.lines(presence)) do
        if line.heading then
            channel = line.channel
        else
            local name, place = line.name, channel
            people[#people + 1] = {
                key = (place or "") .. ":" .. name,
                make = function()
                    return self:personEntry(name, place)
                end,
            }
        end
    end
    local channels, many = {}, 0
    for _, key in ipairs(addon.GuildLinks.order) do
        local link = ready and service:link(key) or nil
        if link or ready and self.manages() == true then
            many = many + 1
            channels[many] = self:channelEntry(key, link)
        end
    end
    channels[#channels + 1] = ready and self:ownEntry() or nil
    self.listed = self.listed or (people[1] and "people" or "channels")
    local entries = self.listed == "people" and people or channels
    if not entries[1] then
        self:showCode(nil)
    end
    local message = presence and L.discordNobody or L.discordEmpty .. "\n" .. L.discordEmptyHint
    self.list:set({
        { "people", words.lists.people, presence and #people or nil },
        { "channels", words.lists.channels, many },
    }, self.listed, entries, not entries[1] and message or nil)
end

--- What «Altro» offers to who may write the addresses.
function View:more()
    local entry = self.list.shown
    if not entry or not entry.channel or self.manages() ~= true then
        return {}
    end
    self.write = self.write
        or Parts.hidden(self.pane, function()
            local shown = self.list.shown
            if shown and shown.channel then
                self.openLink(shown.channel)
            end
        end)
    local link = self.core.discord:link(entry.channel)
    return { { link and L.guildLinkChange or L.guildLinkWrite, self.write, own = true } }
end
