local _, addon = ...
local L, Theme, Art = addon.L, addon.Theme, addon.Art
local colors = Theme.colors
local Detail = {}
Detail.__index = Detail
addon.ReputationDetailView = Detail

-- One reputation over the whole Reputazioni page: its picture with the standing
-- and, below, three chapters. "Come salire" is the road from a standing to the
-- next (ReputationRoad.lua), then the quests as cards
-- (ReputationDetailCards.lua) and the rewards (ReputationRewards.lua).
-- `Detail.ui` holds what they share.
local gap, bandHeight, statusWidth = 10, 76, 210

local function height(text, fallback)
    return math.ceil(text:GetStringHeight() or fallback)
end

local function joined(parts)
    return #parts > 0 and table.concat(parts, " · ") or nil
end

local function standingName(rank)
    return addon.HomeAdvice.standingName(rank)
end

Detail.ui = {
    height = height,
    joined = joined,
    pad = 12,
    standingName = standingName,
    -- From this width on the page has two columns.
    twoColumns = 700,
}

-- The standing and the points to the next one, at the right of the picture.
local function statusPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetSize(statusWidth, 34)
    panel:SetPoint("RIGHT", -16, 0)
    panel.rank = Theme.text(panel, "body", colors.goldBright)
    panel.rank:SetPoint("TOPLEFT")
    panel.rank:SetWordWrap(false)
    panel.missing = Theme.text(panel, "meta", colors.railText)
    panel.missing:SetPoint("TOPRIGHT", 0, -2)
    panel.missing:SetWordWrap(false)
    panel.bar = Theme.progress(panel, 8)
    panel.bar:SetPoint("BOTTOMLEFT")
    panel.bar:SetPoint("BOTTOMRIGHT")
    return panel
end

function Detail.new(core, parent, openMap)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetAllPoints()
    pane:Hide()
    local self = setmetatable({
        core = core,
        pane = pane,
        openMap = openMap,
        chapter = "climb",
        -- The stage and the source opened by a click.
        opened = {},
        cards = {},
        strips = {},
        unnamed = {},
    }, Detail)
    self.band = addon.PageParts.band(pane, core, bandHeight, 0.35)
    self.band:SetPoint("TOPLEFT")
    self.band:SetPoint("TOPRIGHT")
    self.name = Theme.text(self.band.top, "page", colors.goldBright)
    self.name:SetPoint("TOPLEFT", 16, -12)
    self.name:SetWordWrap(false)
    self.summary = Theme.text(self.band.top, "meta", colors.railText)
    self.summary:SetPoint("TOPLEFT", 16, -42)
    self.summary:SetWordWrap(true)
    self.standing = statusPanel(self.band.top)
    self.strip = addon.PageParts.chapters(pane, function(key)
        self:show(key)
    end)
    self.strip:SetPoint("TOPLEFT", self.band, "BOTTOMLEFT", 0, -gap)
    self.strip:SetPoint("TOPRIGHT", self.band, "BOTTOMRIGHT", 0, -gap)
    self.follow = addon.FollowButton.new(self.strip, core, 30, true)
    self.strip.side = self.follow
    local body = CreateFrame("Frame", nil, pane)
    body:SetPoint("TOPLEFT", self.strip, "BOTTOMLEFT", 0, -14)
    body:SetPoint("BOTTOMRIGHT")
    self.body = body
    self.scroll = CreateFrame("ScrollFrame", nil, body, "UIPanelScrollFrameTemplate")
    self.scroll:SetPoint("TOPLEFT")
    self.scroll:SetPoint("BOTTOMRIGHT", -20, 0)
    self.content = CreateFrame("Frame", nil, self.scroll)
    self.content:SetSize(1, 1)
    self.scroll:SetScrollChild(self.content)
    Theme.styleScrollBar(self.scroll)
    self.note = Theme.text(self.content, "meta", colors.secondary)
    self.note:SetPoint("TOPLEFT", 2, 0)
    self.note:SetWordWrap(true)
    local road = CreateFrame("Frame", nil, self.content)
    road:SetPoint("TOPLEFT")
    self.road = addon.GuideBlocks.new(core, road)
    self.rewards = addon.ReputationRewards.new(core, body, 0, openMap)
    return self
end

--- Without its picture and the names of its chapters, which the page of the
--- joystick has over it (PadCover.lua).
function Detail:bare(on)
    if self.covered == on then
        return
    end
    self.covered = on
    self.band:SetShown(not on)
    self.strip:SetShown(not on)
    self.body:SetPoint(
        "TOPLEFT",
        on and self.pane or self.strip,
        on and "TOPLEFT" or "BOTTOMLEFT",
        0,
        on and 0 or -14
    )
end

--- The chapters as { { key, name, count } }.
function Detail.chapters(status)
    local names = L.reputationChapters
    return {
        { "climb", names.climb },
        { "quests", names.quests, #addon.ReputationJourney.get(status.faction.id).quests },
        { "rewards", names.rewards, #status.faction.rewards },
    }
end

--- "1.150 punti a Friendly", or nothing at the end.
function Detail.missing(status)
    return status.complete and ""
        or L.reputationMissing:format(
            addon.HomeAdvice.number(status.size - status.current),
            standingName(status.rank + 1)
        )
end

--- Opens a chapter from its top.
function Detail:show(key)
    self.chapter = key
    self.scroll:SetVerticalScroll(0)
    if self.status then
        self:draw(self.status, self.context)
    end
end

--- Back to the first chapter, for another reputation.
function Detail:reset()
    self.chapter, self.opened = "climb", {}
    self.scroll:SetVerticalScroll(0)
    self.rewards:reset()
end

function Detail:mapped(source)
    local world = addon.WorldMap
    return source and source.map and world and world.available(self.core.platform) == true and source or nil
end

function Detail:zone(source)
    return source.map and addon.NameCatalog.zoneName(self.core.platform, source.map) or nil
end

function Detail:drawChapter()
    local rewards, climb = self.chapter == "rewards", self.chapter == "climb"
    self.scroll:SetShown(not rewards)
    self.rewards.pane:SetShown(rewards)
    self.road.parent:SetShown(climb)
    self.note:SetShown(not climb)
    if rewards then
        self.rewards:draw(self.status, self.context)
        return
    end
    local width = math.max(1, math.floor(self.scroll:GetWidth() or 0))
    local items, top = {}
    if climb then
        top = self:drawRoad(width)
    else
        self.note:SetWidth(width - 4)
        Theme.setText(
            self.note,
            self:questCards(function(item)
                items[#items + 1] = item
            end)
        )
        top = height(self.note, 12) + 10
    end
    self.content:SetSize(width, self:drawCards(items, top, width) + 4)
    local bar = self.scroll.ScrollBar
    if bar and bar.SetShown then
        bar:SetShown(self.content:GetHeight() > (self.scroll:GetHeight() or 0) + 1)
    end
end

function Detail:drawStanding()
    local status, panel = self.status, self.standing
    Theme.setText(panel.rank, status.known and standingName(status.rank) or L.reputationUnknown)
    Theme.setText(panel.missing, Detail.missing(status))
    Theme.setProgress(panel.bar, status.complete and 1 or status.known and status.progress or 0, statusWidth)
end

function Detail:draw(status, context)
    if self.status and self.status.faction.id ~= status.faction.id then
        self.opened = {}
    end
    self.status, self.context = status, context
    local faction = status.faction
    local width = self.pane:GetWidth() or 0
    self.band:show(Art.reputationFile(faction.id))
    Theme.setText(self.name, faction.name)
    local room = math.max(1, width - statusWidth - 56)
    self.name:SetWidth(room)
    self.summary:SetWidth(room)
    Theme.setText(self.summary, L.reputationGuide[faction.id].summary)
    self:drawStanding()
    addon.FollowButton.set(self.follow, addon.Guides.id("reputation", faction.id))
    self.strip:set(Detail.chapters(status), self.chapter)
    self.strip:arrange(width)
    self:drawChapter()
end
