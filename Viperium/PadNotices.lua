local _, addon = ...
local L, Notice, Theme = addon.L, addon.Notifications, addon.Theme
local Inbox, Parts, Date = addon.InboxView, addon.PadParts, addon.CalendarDate
local colors = Theme.colors

-- Notifiche with the joystick: the newest first, and beside it what the chosen
-- one is about. A opens what it speaks of. Which notices there are and their
-- words come from the page of the mouse (InboxView.lua).
local View = {}
View.__index = View
addon.PadNotices = View

local function ago(notice, now)
    return type(notice.at) == "number" and Date.ago(notice.at, now) or nil
end

function View:entryOf(notice, now)
    local title, category, detail, sign = Inbox.written(notice)
    return {
        name = title,
        text = detail and category .. " · " .. detail or category,
        color = notice.read and colors.secondary or nil,
        value = ago(notice, now),
        icon = sign,
        open = function()
            notice.read = true
            self.open(notice)
            self:refresh()
        end,
        sheet = function()
            return {
                title = title,
                text = category,
                note = detail,
                facts = { { L.padNotices.when, ago(notice, now) } },
            }
        end,
    }
end

function View:refresh()
    local core = self.core
    local now = core.platform:serverTime()
    local notices, unread, read = Inbox.notices(core, now), 0, 0
    for _, notice in ipairs(notices) do
        if notice.read then
            read = read + 1
        else
            unread = unread + 1
        end
    end
    self.unread, self.read = unread, read
    local names = { { "all", L.padNotices.lists.all, #notices } }
    if unread > 0 or self.listed == "unread" then
        names[2] = { "unread", L.padNotices.lists.unread, unread }
    end
    local entries = {}
    for index = #notices, 1, -1 do
        local notice = notices[index]
        if self.listed == "all" or not notice.read then
            entries[#entries + 1] = {
                key = notice,
                make = function()
                    return self:entryOf(notice, now)
                end,
            }
        end
    end
    local none = self.listed == "unread" and L.noticeNoUnread or L.noNotifications
    self.list:set(names, self.listed, entries, not entries[1] and none or nil)
end

--- What «Altro» offers over all of them.
function View:more()
    local more = {}
    if (self.unread or 0) > 0 then
        more[1] = { L.noticeMarkRead, self.markRead }
    end
    if (self.read or 0) > 0 then
        more[#more + 1] = { L.noticeDeleteRead:format(self.read), self.deleteRead }
    end
    more[#more + 1] = { L.noticeOptionsOpen, self.options }
    return more
end

function View.new(core, frame, heading, open, _, openSettings)
    local pane = Parts.pane(frame, heading)
    local self = setmetatable({ core = core, pane = pane, open = open, listed = "all", signed = true }, View)
    self.list = addon.PadList.new(core, pane, function(key)
        self.listed = key
        self:refresh()
    end)
    self.markRead = Parts.hidden(pane, function()
        for _, notice in ipairs(Inbox.notices(core, core.platform:serverTime())) do
            notice.read = true
        end
        self:refresh()
    end)
    self.deleteRead = Parts.hidden(pane, function()
        Notice.deleteRead(core.settings, core.character, core.identity.key, core.platform:serverTime())
        self:refresh()
    end)
    self.options = Parts.hidden(pane, openSettings)
    return self
end
