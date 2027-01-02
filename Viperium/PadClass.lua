local _, addon = ...
local L = addon.L

-- Classe with the joystick: the build with its picture on top, the chapters of its
-- guide under it, turned by LB and RB, while LT and RT go from the guide for the
-- dungeons to the one for PvP and to the quests of the class. What the chapters say
-- is the page of the mouse, larger (PadCover.lua).
local View = addon.PadGallery.page()
View.under = true
-- LT and RT turn the three also in the quests, which have no chapters: one goes
-- back with the button that led there.
View.farTabs = true
addon.PadClass = View

function View.opened()
    return true
end

function View:show(chapter)
    self.mouse:choose(chapter)
    -- A goes on by one ability, X stops and starts them.
    local ui, player = addon.GamepadPage.ui, self.mouse.player
    if chapter == "rotation" and ui and player then
        ui.frame.begin = player.next
    end
end

function View:bare(on)
    local mouse = self.mouse
    mouse:bare(on)
    -- Its choices come down from the corner of the page, without the menu in sight.
    mouse.builds.host = on and mouse.pane or nil
end

function View:head()
    local mouse = self.mouse
    local build = mouse.build
    if not build then
        return { title = "" }
    elseif mouse.questMode then
        return {
            title = L.classGuideClassNames[mouse.classID],
            text = mouse:questSummary(),
            subject = self:picture(),
        }
    end
    return {
        title = build.name,
        text = build.id == mouse.ownBuild and L.padClass.own or L.padClass.other,
        about = mouse.section == mouse:sections()[1][1] and build.about or nil,
        subject = self:picture(),
        chapters = mouse:sections(),
        chapter = mouse.section,
    }
end

function View:picture()
    return self:subject(addon.Art.picture(addon.ClassGuide.get(self.mouse.classID).cover))
end

function View:more()
    local mouse = self.mouse
    return mouse.build and not mouse.questMode and { { L.classGuideChange, mouse.builds } } or {}
end

-- What the window asks of the page is known by that of the mouse.
for _, name in ipairs({ "shellTab", "openShellTab", "openQuest", "hasQuests", "open" }) do
    View[name] = function(self, ...)
        local first = self.mouse[name](self.mouse, ...)
        if self.pane:IsVisible() then
            self:settle()
        end
        return first
    end
end
-- Its tabs are in the bar, not a path.
View.shellPath = false

function View.new(core, frame, heading, mouse)
    local self = addon.PadGallery.new(View, core, frame, heading, mouse)
    self.cover:scrolls(mouse.scroll, mouse.listScroll)
    return self
end
