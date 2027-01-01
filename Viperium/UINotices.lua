local _, addon = ...
-- The notices: how many are unread, the small windows that show them for a
-- moment on the screen, and their example for the settings.
local L = addon.L
local colors = addon.Theme.colors
local UI = addon.UI

-- Unread notices for the bell badge. The visibility checks run at most once
-- a second unless the stored notices or their read state change.
function UI:unreadNotices()
    local core, Notice = self.core, addon.Notifications
    if not core:ready() then
        return 0
    end
    local at = core.platform:serverTime()
    local entries = Notice.list(core.settings, core.character, at)
    local pending = {}
    for _, entry in ipairs(entries) do
        if not entry.read then
            pending[#pending + 1] = entry
        end
    end
    local key = table.concat({ tostring(at), #entries, #pending, tostring(core.character) }, ":")
    if self.unreadKey ~= key then
        local unread = 0
        for _, entry in ipairs(pending) do
            if Notice.visible(core, entry) then
                unread = unread + 1
            end
        end
        self.unreadKey, self.unreadCount = key, unread
    end
    return self.unreadCount
end

function UI:notify(key, subject, points, entry, importance)
    local core, Notice = self.core, addon.Notifications
    if not addon.pageAvailable(Notice.page(key)) then
        return
    end
    local guild = core.identity and core.identity.key
    if not core:verified() then
        return
    end
    -- The race window already tells its points as they arrive.
    if key == "noticeCompetitionPoints" and self.raceHud and self.raceHud:tells(subject) then
        return
    end
    local presentation = Notice.presentation(core.settings, key)
    if presentation ~= "popup" and presentation ~= "toast" then
        return
    end
    if addon.GroupAlert and addon.GroupAlert.offers(key) then
        -- It waits with the searches of the guild until it is answered.
        if self.groupAlert then
            self.groupAlert:tick()
        end
        return
    end
    local notice = {
        key = key,
        subject = subject,
        guild = guild,
        points = points,
        entry = entry,
        importance = importance,
    }
    if core.platform:inCombat() or not self:showNotice(notice) then
        local pending = self.pendingNotices or {}
        self.pendingNotices = pending
        local drop
        for index, other in ipairs(pending) do
            if key == "noticeCompetitionPoints" and other.key == key and other.subject == subject then
                -- As on the card: the points of a race add up.
                other.points, other.entry = other.points + points, entry
                return
            end
            drop = drop or Notice.tier(other.key) ~= "high" and index
        end
        if #pending >= 5 then
            if not drop and Notice.tier(key) ~= "high" then
                return -- the ones that wait all matter more: the center has it
            end
            table.remove(pending, drop or 1)
        end
        pending[#pending + 1] = notice
    end
end

-- The sound of a notice is the one of its category.
local function sound(core, key)
    local kind = key == "noticeGroupInterest" and "interest" or addon.Notifications.category(key)
    addon.Sounds.play(core, kind)
end

--- Shows a notice now. Returns false when it has to wait for room.
function UI:showNotice(notice)
    local core, Notice, Card = self.core, addon.Notifications, addon.NoticeCard
    local key, entry, points = notice.key, notice.entry, notice.points
    local alert = self.groupAlert
    local card, updates = self:noticeSlot(notice)
    if not card then
        return false
    end
    if addon.GroupAlert and addon.GroupAlert.handles(key) then
        -- Who wants to join comes before the searches, which wait for longer.
        if alert and alert:shown() and not alert:offering() then
            return false
        end
        alert = alert or addon.GroupAlert.new(self)
        self.groupAlert = alert
        if alert:show(key, entry) then
            addon.GamepadKeys.shake(core)
            sound(core, key)
            return true
        end
    end
    if updates and key == "noticeCompetitionPoints" then
        points = points + card.notice.points
        notice.points = points
    end
    local prefs = core.settings and Notice.preferences(core.settings) or {}
    local high = Notice.tier(key) == "high"
    local pinned = Notice.persistent[key] == true and prefs.eventPersistent ~= false
    local kicker, title, detail = Notice.parts(key, notice.subject, points, notice.importance)
    local facts = Card.facts(core, entry)
    if facts.detail then
        -- Without a name of its own the subject comes first, then what to do.
        if not detail then
            detail = facts.detail
        elseif notice.subject then
            detail = detail .. "\n" .. facts.detail
        else
            detail = facts.detail .. "\n" .. detail
        end
    end
    card.notice, card.pinned = notice, pinned
    card:present({
        kicker = kicker,
        title = title,
        detail = detail,
        accent = high and colors.goldTitle or colors.mint,
        icon = Notice.icon(key, entry and entry.page),
        itemIcon = facts.itemIcon,
        picture = facts.picture,
        hint = self:noticeTarget(entry) and L.noticeOpen or nil,
        seconds = not pinned and Notice.duration(core.settings) or nil,
    })
    if not updates then
        sound(core, key)
    end
    return true
end

-- Notices on screen together, the group search included.
local MAX_NOTICES = 3

--- Whether one more notice finds its place on the screen.
function UI:noticeRoom()
    local shown = self.groupAlert and self.groupAlert:shown() and 1 or 0
    for _, card in ipairs(self.toasts) do
        shown = shown + (card:IsShown() and 1 or 0)
    end
    return shown < MAX_NOTICES
end

--- The card for a notice: the one that already tells the same thing, which is
--- then brought up to date (second result), or a free one; nil without room.
function UI:noticeSlot(notice)
    local entity = notice.entry and notice.entry.entity
    local free
    local shown = self.groupAlert and self.groupAlert:shown() and 1 or 0
    for _, card in ipairs(self.toasts) do
        local other = card:IsShown() and card.notice
        if card:IsShown() then
            shown = shown + 1
        else
            free = free or card
        end
        if other and other.key == notice.key then
            local counted = notice.key == "noticeCompetitionPoints"
            if
                counted and other.subject == notice.subject
                or not counted and entity and other.entry and other.entry.entity == entity
            then
                return card, true
            end
        end
    end
    if shown >= MAX_NOTICES then
        return nil
    end
    return free or self:newNoticeCard(), false
end

function UI:newNoticeCard()
    local card
    card = addon.NoticeCard.new(self.core, function()
        self:closeNotice(card)
    end, function()
        local entry = card.notice and card.notice.entry
        if self:noticeTarget(entry) then
            self:closeNotice(card)
            entry.read = true
            self:show()
            self:openNotice(entry)
        end
    end)
    self.toasts[#self.toasts + 1] = card
    return card
end

--- The page a notice opens with a click, or nil.
function UI.noticeTarget(_, entry)
    local page = entry and addon.Notifications.page(entry.key, entry.page)
    return page and addon.pageAvailable(page) and page or nil
end

--- Closes a notice and lets the next waiting one through.
function UI:closeNotice(card)
    card:Hide()
    card.notice, card.pinned = nil, nil
    self:combatEnded()
end

--- Takes away the notices of another guild. While the client names none, after
--- a loading screen, those on screen wait and come back with it.
function UI:refreshNotices()
    local core = self.core
    local guild = core:ready() and core.identity and core.identity.key
    for index = #self.toasts, 1, -1 do
        local card = self.toasts[index]
        local notice = card:IsShown() and card.notice
        if notice and notice.guild ~= guild then
            card:Hide()
            card.notice, card.pinned = nil, nil
            if not guild then
                self.pendingNotices = self.pendingNotices or {}
                table.insert(self.pendingNotices, 1, notice)
            end
        end
    end
    if guild and self.pendingNotices and self.pendingNotices[1] then
        self:combatEnded()
    end
end

--- Hides every notice on screen, the group search included.
function UI:hideNotices()
    for _, card in ipairs(self.toasts) do
        card:Hide()
        card.notice, card.pinned = nil, nil
    end
    if self.groupAlert and self.groupAlert.card then
        self.groupAlert.card:Hide()
    end
end

function UI:noticesShown()
    for _, card in ipairs(self.toasts) do
        if card:IsShown() then
            return true
        end
    end
    return self.groupAlert ~= nil and self.groupAlert:shown()
end

--- A sample notice for the options: it shows the place, the size and the
--- sound just chosen, and can be dragged.
function UI:previewNotice()
    local sample
    for _, card in ipairs(self.toasts) do
        sample = card:IsShown() and card.sample and card or sample
    end
    addon.NoticeCard.arrange()
    sample = sample or self:noticeSlot({ key = "sample" })
    if not sample then
        return
    end
    sample.notice = nil
    sample:present({
        kicker = L.noticeSampleKicker,
        title = L.noticeSampleTitle,
        detail = L.noticeSampleDetail,
        icon = "notifications",
        seconds = 15,
    })
    sample.sample = true
    addon.Sounds.play(self.core, "announcements")
end

--- Shows the notices that waited for room, for the end of a fight or for the
--- guild, as many as there is place for.
function UI:combatEnded()
    local core, Notice = self.core, addon.Notifications
    local pending = self.pendingNotices
    if not pending or core.platform:inCombat() or not core:verified() then
        return
    end
    local guild = core.identity and core.identity.key
    local waiting = {}
    for _, notice in ipairs(pending) do
        local presentation = Notice.presentation(core.settings, notice.key)
        local entry = notice.entry
        -- Skip notices read meanwhile in the center or made obsolete.
        if
            notice.guild == guild
            and (presentation == "popup" or presentation == "toast")
            and (not entry or not entry.read and Notice.visible(core, entry))
            and not self:showNotice(notice)
        then
            waiting[#waiting + 1] = notice
        end
    end
    self.pendingNotices = waiting
end
