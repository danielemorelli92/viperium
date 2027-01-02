local _, addon = ...
local L, Gallery = addon.L, addon.PadGallery

-- Two pages of the mouse under the head of the joystick (PadCover.lua), which have
-- no choice of pictures before them: a feast of the game and one quest of a dungeon.

-- Feste del gioco: LB and RB turn the chapters of the guide of the feast.
local Feast = Gallery.page()
-- Its chapters stand under the head: the bar has the tabs of Scoperte.
Feast.under, Feast.farTabs = true, true
addon.PadFeast = Feast

function Feast.opened()
    return true
end

-- It is not in the path of the bar, as with the mouse.
Feast.shellPath = false

function Feast:open(key)
    self.mouse:open(key)
    self:settle()
end

function Feast:show(chapter)
    self.mouse:show(chapter)
end

function Feast:bare(on)
    self.mouse:bare(on)
    -- Its choices come down from the corner of the page, without the menu in sight.
    self.mouse.events.host = on and self.mouse.pane or nil
end

function Feast:head()
    local mouse = self.mouse
    local event = mouse.event
    if not event then
        return { title = "" }
    end
    return {
        title = event.guide.name,
        text = mouse.meta:GetText(),
        subject = self:subject(addon.Art.picture(event.guide.cover)),
        chapters = mouse.chapters,
        chapter = mouse.section,
    }
end

--- «Altro»: the feast in Panoramica and, with two at once, the other one.
function Feast:more()
    local mouse = self.mouse
    local more = mouse.event and self.following(addon.Guides.id("holiday", mouse.event.key)) or {}
    if #(mouse.running or {}) > 1 then
        more[#more + 1] = { L.worldEventChange, mouse.events }
    end
    return more
end

function Feast.new(core, frame, heading, mouse)
    local self = Gallery.new(Feast, core, frame, heading, mouse)
    self.cover:scrolls(mouse.scroll)
    self.following = addon.PadParts.following(core, self.pane, function()
        addon.GameWindows.ui:openTab("overview")
    end)
    return self
end

-- A quest of a dungeon: LT and RT go to the one before and after, with the path of
-- the bar. Its next step has the golden button of the page.
local Quest = Gallery.page()
addon.PadDungeonQuest = Quest

function Quest.opened()
    return true
end

function Quest:open(key, quest)
    self.mouse:open(key, quest)
    self:settle()
end

function Quest:itemInfoUpdated(...)
    self.mouse:itemInfoUpdated(...)
end

function Quest:bare(on)
    self.mouse:bare(on)
end

function Quest:head()
    local mouse = self.mouse
    local row = mouse:row(mouse.quest)
    self.subjects = self.subjects or {}
    if mouse.key and not self.subjects[mouse.key] then
        self.subjects[mouse.key] = addon.Art.dungeonSubject(mouse.key)
    end
    return {
        title = (row and mouse.name or mouse.title):GetText() or "",
        text = (row and mouse.meta or mouse.count):GetText() or "",
        subject = self.subjects[mouse.key],
    }
end

function Quest:more()
    local mouse = self.mouse
    return mouse.onQuest and mouse:row(mouse.quest) and { { L.activityOpenQuest, mouse.journal } } or {}
end

function Quest.new(core, frame, heading, mouse)
    local self = Gallery.new(Quest, core, frame, heading, mouse)
    self.cover:scrolls(mouse.scroll)
    return self
end
