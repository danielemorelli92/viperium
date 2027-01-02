local _, addon = ...

-- A page whose first screen is made of pictures and whose others are still those
-- of the mouse, larger: Reputazioni, Professioni, Scoperte. It stands over the
-- view of the mouse, the same one the rest of the addon knows, and asks it for
-- everything; only the pictures to choose from are its own (PadShelves.lua).
--
-- A page gives opened() (whether the view of the mouse shows more than the
-- choice), draw() and, when LT and RT turn its groups, turn(key). With head() what
-- is opened has the head of a page of the joystick too (PadCover.lua), and bare(on)
-- takes that of the mouse away.
local Gallery = { overMouse = true }
Gallery.__index = Gallery
addon.PadGallery = Gallery

--- What «Altro» offers over the pictures; on the other screens it is what the
--- page has.
function Gallery.more()
    return {}
end

function Gallery:shellPath()
    return self.mouse:shellPath()
end

--- Shows the pictures, or the view of the mouse with what was opened.
function Gallery:settle()
    local inside, mouse = self:opened(), self.mouse
    local changed = self.inside ~= inside
    self.inside, self.signed = inside, not inside
    if self.shelves then
        self.shelves.pane:SetShown(not inside)
    end
    mouse.pane:SetShown(inside)
    if not self.cover then
        mouse.pane:SetScale(addon.GamepadStage.zoom)
    elseif inside then
        self:bare(true)
        changed = self.cover:dress(self:head()) or changed
    else
        self.cover.sheet.pane:Hide()
    end
    if not inside then
        self:draw()
    elseif changed then
        -- It was drawn without being seen, when it had no size.
        mouse:refresh(true)
    end
end

function Gallery:refresh(force)
    self.mouse:refresh(force)
    self:settle()
end

--- `class` is the page; `mouse` its view, which stays a page of the window too.
function Gallery.new(class, core, frame, heading, mouse)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetAllPoints()
    -- The picture of the page goes under the bar, which belongs to the window.
    pane:SetFrameLevel(frame:GetFrameLevel() or 1)
    local self = setmetatable({ core = core, pane = pane, mouse = mouse, signed = true }, class)
    if self.draw then
        self.shelves = addon.PadShelves.new(core, pane, heading)
    end
    if self.head then
        self.cover = addon.PadCover.new(core, pane, heading, mouse.pane, function(chapter)
            self:show(chapter)
            self:settle()
        end, self.under)
    end
    if self.turn then
        self.shelves:turning(function(key)
            self:turn(key)
            self.shelves:fresh()
            self:draw()
        end)
    end
    -- Opened or closed from inside the view of the mouse.
    local told = mouse.onTab
    mouse.onTab = function()
        if pane:IsShown() then
            self:settle()
            if self.onTab then
                self.onTab()
            end
        elseif told then
            told()
        end
    end
    pane:SetScript("OnHide", function()
        mouse.pane:Hide()
        if self.cover and self.cover.dressed then
            self.cover:undress()
            self:bare(false)
        end
    end)
    return self
end

--- A page that stands on this one.
function Gallery.page()
    local page = setmetatable({}, { __index = Gallery })
    page.__index = page
    return page
end

-- Reputazioni ------------------------------------------------------------------------

local L = addon.L
local Reputations = Gallery.page()
addon.PadReputations = Reputations

function Reputations:opened()
    return self.mouse.selected ~= nil or self.mouse.wanted ~= nil
end

function Reputations:select(id)
    self.mouse:select(id)
    self:settle()
end

function Reputations:selectReward(id, reward)
    self.mouse:selectReward(id, reward)
    self:settle()
end

function Reputations:turn(filter)
    self.mouse.filter = filter
end

function Reputations:entryOf(status)
    local faction, mouse = status.faction, self.mouse
    local standing, fraction = mouse.cardStanding(status)
    local info = mouse.cardInfo(status, mouse.context.level)
    return {
        key = faction.id,
        title = faction.name,
        count = standing,
        fraction = fraction,
        finished = status.complete,
        label = standing,
        lines = { info, L.reputationGuide[faction.id].summary },
        subject = self:subject(addon.Art.reputationFile(faction.id)),
        open = function()
            self:select(faction.id)
        end,
    }
end

function Reputations:draw()
    local mouse = self.mouse
    if not mouse.rows then
        self.shelves:set({}, L.reputationPageLoading)
        return
    end
    local rows, counts, chosen = mouse:listed()
    chosen = chosen or "all"
    local names, at, words = {}, 1, L.padGallery.reputations
    for index, filter in ipairs({ "useful", "started", "all" }) do
        names[index] = { filter, words[filter], counts[filter] }
        at = filter == chosen and index or at
    end
    local entries = {}
    for index, status in ipairs(rows) do
        entries[index] = self:entryOf(status)
    end
    self.shelves:set(
        { { entries = entries } },
        not entries[1] and (chosen == "useful" and L.reputationNoneUseful or L.reputationNoneStarted) or nil
    )
    self.shelves.bar:set(names, at, math.min(700, self.shelves.width))
end

--- The same table for the same picture: a card draws it again only when another
--- one takes its place.
function Gallery:subject(file)
    self.subjects = self.subjects or {}
    self.subjects[file] = self.subjects[file] or { file = file }
    return self.subjects[file]
end

function Reputations:show(chapter)
    self.mouse:show(chapter)
end

-- The view of the mouse is made a little at a time: there may be nothing yet.
function Reputations:bare(on)
    local guide = self.mouse.guide
    if guide then
        if not self.faded then
            self.faded = true
            self.cover:scrolls(guide.scroll, guide.rewards.scroll, guide.rewards.cardScroll)
        end
        guide:bare(on)
    end
end

function Reputations:head()
    local guide = self.mouse.guide
    local status, Detail = guide and guide.status, addon.ReputationDetailView
    if not status then
        return { title = "" }
    end
    local faction, missing = status.faction, Detail.missing(status)
    local standing = status.known and Detail.ui.standingName(status.rank) or L.reputationUnknown
    return {
        title = faction.name,
        text = missing ~= "" and standing .. " · " .. missing or standing,
        about = L.reputationGuide[faction.id].summary,
        subject = self:subject(addon.Art.reputationFile(faction.id)),
        fraction = status.complete and 1 or status.known and status.progress or 0,
        chapters = Detail.chapters(status),
        chapter = guide.chapter,
    }
end

--- «Altro» puts the guide in Panoramica, or takes it away.
function Reputations:more()
    local id = self.inside and self.mouse.selected
    return id and self.following(addon.Guides.id("reputation", id)) or {}
end

function Reputations.new(core, frame, heading, mouse)
    local self = Gallery.new(Reputations, core, frame, heading, mouse)
    self.following = addon.PadParts.following(core, self.pane, function()
        addon.GameWindows.ui:openTab("overview")
    end)
    return self
end

-- Scoperte ---------------------------------------------------------------------------

local Discoveries = Gallery.page()
addon.PadDiscoveries = Discoveries

function Discoveries:opened()
    return self.mouse.current ~= nil
end

function Discoveries:select(key)
    self.mouse:select(key)
    self:settle()
end

function Discoveries:showRecommendation(row)
    self.mouse:showRecommendation(row)
    self:settle()
end

function Discoveries:itemInfoUpdated(item)
    local asked = self.mouse.requested[item]
    self.mouse:itemInfoUpdated(item)
    if asked and not self.inside then
        self:draw()
    end
end

function Discoveries:turn(filter)
    self.mouse.filter = filter
end

function Discoveries:entryOf(row)
    local mouse, platform = self.mouse, self.core.platform
    local status = mouse.statusText(row)
    local zone = mouse.zoneOf(platform, row)
    local level = L.specialFromLevel:format(row.special.minimum or row.special.level)
    local place = zone and zone .. " · " .. level or level
    local color = addon.Theme.qualityColor(addon.Theme.itemQuality(row.special.item))
    local begun = row.state ~= "later" and status ~= ""
    local first = row.state == "now" and (mouse:actionsOf(row) or {})[1]
    return {
        key = row.special.key,
        item = row.special.item,
        color = row.state ~= "later" and color or addon.Theme.colors.secondary,
        title = mouse:itemName(row),
        text = begun and status or place,
        label = L.specialKinds[row.special.kind],
        lines = { addon.HomeAdvice.specialBenefit(row) or "", begun and status .. " · " .. place or place },
        subject = row.map and self:zone(row.map) or self:subject(addon.Art.picture("BannerProgression")),
        open = function()
            self:select(row.special.key)
        end,
        primary = first and not first.disabled and first or nil,
    }
end

-- The picture of where it is obtained.
function Discoveries:zone(map)
    self.zones = self.zones or {}
    self.zones[map] = self.zones[map] or { map = map }
    return self.zones[map]
end

function Discoveries:draw()
    local mouse = self.mouse
    local rows = mouse.rows or {}
    local counts = { todo = 0, done = 0, all = #rows }
    for _, row in ipairs(rows) do
        local group = row.state == "done" and "done" or "todo"
        counts[group] = counts[group] + 1
    end
    local names, at = {}, 1
    for index, filter in ipairs({ "todo", "done", "all" }) do
        names[index] = { filter, L.specialFilters[filter], counts[filter] }
        at = filter == mouse.filter and index or at
    end
    local shelves = {}
    local kinds, byKind = mouse:listed(rows)
    for index, kind in ipairs(kinds) do
        local entries = {}
        for place, row in ipairs(byKind[kind]) do
            entries[place] = self:entryOf(row)
        end
        shelves[index] = { title = L.specialKindNames[kind], tiles = true, entries = entries }
    end
    self.shelves:set(shelves, not kinds[1] and (rows[1] and L.specialNone or L.specialEmpty) or nil)
    self.shelves.bar:set(names, at, math.min(700, self.shelves.width))
end

function Discoveries:bare(on)
    self.mouse:bare(on)
end

function Discoveries:head()
    local mouse = self.mouse
    local row = mouse.current
    local status = mouse.statusText(row)
    local first = (mouse:actionsOf(row) or {})[1]
    return {
        title = mouse:itemName(row),
        color = addon.Theme.qualityColor(addon.Theme.itemQuality(row.special.item)),
        text = addon.joined(L.specialKinds[row.special.kind], status ~= "" and status or nil),
        subject = row.map and self:zone(row.map) or self:subject(addon.Art.picture("BannerProgression")),
        gold = first and not first.disabled and first or nil,
    }
end

function Discoveries.new(core, frame, heading, mouse)
    local self = Gallery.new(Discoveries, core, frame, heading, mouse)
    self.cover:scrolls(mouse.detail)
    return self
end

-- Professioni ------------------------------------------------------------------------

local Professions = Gallery.page()
addon.PadProfessions = Professions

-- Without professions, or without the guild, the view of the mouse says what to do.
function Professions:opened()
    local mouse = self.mouse
    return mouse.selectedSkill ~= nil or not (mouse.skills and mouse.skills[1])
end

function Professions:showSkill(id, path)
    self.mouse:showSkill(id, path)
    self:settle()
end

function Professions:entryOf(skill)
    local mouse = self.mouse
    local step = mouse.nextSteps and mouse.nextSteps[skill.id] or {}
    local combined = skill.id == "combined"
    local first = combined and skill.fishing or skill
    local other = combined and skill.cooking or skill.farmingSkinning or skill.gathering
    local function rank(row)
        return ("%s %s"):format(mouse.ui.skillName(row), mouse.skillRank(row))
    end
    local ranks = other and rank(first) .. " · " .. rank(other) or mouse.skillRank(first)
    local whole = addon.isInteger(first.maximum, 1, 65535) and addon.isInteger(first.rank, 0, first.maximum)
    return {
        key = "skill:" .. skill.id,
        title = mouse.cardName(skill),
        count = other and mouse.skillRank(first) .. " · " .. mouse.skillRank(other) or ranks,
        fraction = whole and first.rank / first.maximum or nil,
        finished = whole and first.rank >= 300,
        label = step.chip and step.chip[2] or "",
        mark = step.fresh and L.specialization.chapters[2] or nil,
        fresh = step.fresh,
        lines = { step.line or "", ranks },
        subject = self:subject(addon.Art.professionPicture(combined and 356 or skill.id)),
        open = function()
            mouse:openSkill(skill.id)
            self:settle()
        end,
    }
end

function Professions:bare(on)
    self.mouse:bare(on)
end

function Professions:show(chapter)
    self.mouse:openChapter(chapter == "special" and 2 or 1)
end

--- The choice, or another guide, begins where there is something to do.
function Professions:settle()
    Gallery.settle(self)
    local page = self.inside and self.mouse.chapter == 2 and self.mouse.specialization
    local seen = page and (page.key or "choice") or nil
    if seen and seen ~= self.seen then
        -- Read again: the golden button of the head is known only now.
        addon.GameWindows.ui.frame.begin, addon.GamepadPage.settling = page:begin(), true
    end
    self.seen = seen
end

function Professions:head()
    local mouse = self.mouse
    local skill = mouse:shownSkill()
    if not skill then
        return { title = L.navigationTabs.rewardRecipeMaterials }
    end
    local entry, chapters = self:entryOf(skill), L.specialization.chapters
    -- Started, the guide is stopped from «Altro»: X never undoes.
    local special = mouse:specialChapter()
    local second = special ~= nil and mouse.chapter == 2
    local fresh = addon.SpecializationNotice.fresh(self.core, addon.Specializations.professions(skill))
    local starts = mouse.guideToggle:IsShown() and not mouse.farmingEnabled
    -- Among the paths X chooses: no second golden button.
    if second and mouse.specialization and not mouse.specialization.key then
        starts = false
    end
    return {
        title = entry.title,
        text = entry.lines[2],
        subject = entry.subject,
        fraction = entry.fraction,
        chapters = special and { { "path", chapters[1] }, { "special", special, fresh } } or nil,
        chapter = second and "special" or "path",
        gold = starts and {
            L.farmToggleOff,
            function()
                mouse:setGuidamiActive(true, true)
                addon.WorldMap.makeRoom()
            end,
        } or nil,
    }
end

--- «Altro» stops the guide and puts the profession in Panoramica.
function Professions:more()
    local mouse = self.mouse
    local skill = self.inside and mouse:shownSkill()
    if not skill then
        return {}
    end
    local id = skill.id == "combined" and skill.fishing.id or skill.id
    local more = self.following(addon.Guides.id("profession", id))
    if mouse.farmingEnabled then
        table.insert(more, 1, { L.farmToggleOn, self.stop })
    end
    return more
end

function Professions:draw()
    local mouse, entries = self.mouse, {}
    for index, skill in ipairs(mouse.skills or {}) do
        entries[index] = self:entryOf(skill)
    end
    local shelves = { { entries = entries } }
    if self.core.crafting and mouse.openCrafting and self.core:verified() then
        local text, registered = mouse:artisanLine()
        local title = registered and L.professionGuildOpen or L.professionGuildJoin
        shelves[2] = {
            title = L.professionGuildTitle,
            tiles = true,
            entries = {
                {
                    key = "artisan",
                    icon = "crafting",
                    title = title,
                    text = registered and L.padGallery.orders or L.padGallery.artisan,
                    label = L.professionGuildTitle,
                    lines = { text },
                    subject = self:subject(addon.Art.picture("BannerCrafting")),
                    open = function()
                        mouse.openCrafting(registered)
                    end,
                },
            },
        }
    end
    self.shelves:set(shelves)
end

function Professions.new(core, frame, heading, mouse)
    local self = Gallery.new(Professions, core, frame, heading, mouse)
    self.cover:scrolls(mouse.scroll)
    self.following = addon.PadParts.following(core, self.pane, function()
        addon.GameWindows.ui:openTab("overview")
    end)
    self.stop = addon.PadParts.hidden(self.pane, function()
        mouse:stopGuidami(true)
        self:settle()
    end)
    -- The view goes on reading by itself: what it finds is drawn here too.
    mouse.onSkills = function()
        if self.pane:IsVisible() then
            self:settle()
        end
    end
    return self
end
