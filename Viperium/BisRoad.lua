local _, addon = ...
local L = addon.L
-- The road to the best pieces as the page and Panoramica read it: the goal
-- chosen, how far each goal is, where to go now. It reads the character again
-- at most every few seconds and keeps the last answer for who only looks.
local Bis = {}
Bis.__index = Bis
addon.BisRoad = Bis

-- Seconds before the road is read again, and before what is known of each piece
-- (artisans, standings, quests) is.
local reread, renew = 3, 30

-- The road is shown from this level (owner, 2027-01-01): before it, what it says
-- is too far away.
Bis.level = 56

--- Whether the character has the level of the road; not while it is unknown.
function Bis.open(core)
    local level = core.groups and core.groups:level()
    return type(level) == "number" and level >= Bis.level
end

--- The goals of the page, the own pieces only while "Lo voglio" is shown.
function Bis.modes()
    return addon.Wishes.enabled and { "pre", "raid", "own" } or { "pre", "raid" }
end

--- A reading of its own; with a `build` the road of that one, whatever the
--- character plays.
function Bis.new(core, build)
    return setmetatable({ core = core, build = build, cache = {}, til = 0 }, Bis)
end

--- The road of the build in play, the one Panoramica shows.
function Bis.of(core)
    -- A rehearsal reads through to the real core: it needs its own.
    if not core.bisRoad or core.bisRoad.core ~= core then
        core.bisRoad = Bis.new(core)
    end
    return core.bisRoad
end

--- The builds of the character's class that have a list, by role.
function Bis.builds(core)
    local member = core.roster.members[core.character]
    local builds = {}
    for _, row in ipairs(member and addon.UpgradeView.buildProfiles(member) or {}) do
        if row.kind == "model" and addon.PreRaidData.lists[row.id] then
            builds[#builds + 1] = row.id
        end
    end
    return builds
end

--- The goal the player chose: "pre", "raid" or "own". Before a choice, the own
--- pieces when some are followed, else the best ones before the raids.
function Bis:mode()
    local mode = self.core.settings and self.core.settings.wishMode
    if mode == "pre" or mode == "raid" or mode == "own" and addon.Wishes.enabled then
        return mode
    end
    return #self.core.wishes:followed() > 0 and "own" or "pre"
end

function Bis:choose(mode)
    self.core.settings.wishMode = mode
    self:dirty()
end

--- The list or the goal changed: the next reading is a new one.
function Bis:dirty()
    self.at = nil
end

--- What is known of a piece (WishRoad.facts); `raids` looks in the raids first.
function Bis:facts(id, raids)
    local kept = self.cache[id]
    if not kept or raids and not kept.raids then
        kept = addon.WishRoad.facts(self.core, id, raids)
        kept.raids = raids
        self.cache[id] = kept
    end
    return kept
end

--- The road of the goal chosen (WishRoad.read), and whether it is a new
--- reading. `road.goals` = { pre, raid, own }, each { done, total }.
function Bis:read()
    local core = self.core
    local squads, now = addon.Squads.of(core), core.platform:time() or 0
    local known = self.build and squads:fitOf(self.build, now) or squads:fit(core.character)
    local revision = core.wishes.revision
    if
        self.at
        and self.known == known
        and self.wishes == revision
        and now >= self.at - reread
        and now < self.at
    then
        return self.road, false
    end
    if now >= self.til or now < self.til - renew then
        self.cache, self.til = {}, now + renew
    end
    local mode = self:mode()
    local road = addon.WishRoad.read(core, mode, known, self.cache)
    road.mode, road.state, road.other = mode, known.state, self.build ~= nil
    road.goals = road.stops and addon.GearRoad.goals(road.stops) or {}
    local got = core.wishes:got()
    road.goals.own = { done = got, total = got + #core.wishes:followed() }
    self.known, self.wishes, self.at, self.road = known, revision, now + reread, road
    return road, true
end

--- How many of the best pieces before the raids the player has, { done, total },
--- from the last reading; nil before it.
function Bis:beforeRaids()
    return self.road and self.character == self.core.character and self.road.goals.pre or nil
end

--- The first card of Panoramica from the last reading, nil with nothing to say.
function Bis:card()
    local road, core = self.road, self.core
    if not road or road.unread or self.character ~= core.character then
        return nil
    end
    local Parts, W = addon.WishParts, L.bis
    local goal, step = road.goals[road.mode], road.steps[1]
    if goal.total == 0 then
        return nil
    end
    local row = {
        kind = W.cardKind:format(W.modes[road.mode]),
        count = Parts.progress(goal),
        fraction = goal.done / goal.total,
        finished = goal.done == goal.total,
        edge = addon.Theme.colors.success,
        page = "bisRoad",
        target = "todo",
    }
    if step then
        local seekers = step.dungeon and #core.wishes:seekersIn(step.dungeon) or 0
        row.title = Parts.place(core, step)
        row.subject = Parts.subject(step)
        row.text = step.climb and Parts.climbFor(core, step)
            or Parts.gives(step) .. (seekers > 0 and " · " .. Parts.seeking(seekers) or "")
    else
        row.title = row.finished and W.cardDone or W.meanwhile
        row.subject = { file = addon.Art.picture("GuildFire") }
        row.text = not row.finished and Parts.forYou(goal.total - goal.done) or nil
    end
    return row
end

-- A sign of what the card says: Panoramica is drawn again only when it changes.
local function sign(card)
    return card and table.concat({ card.kind, card.count, card.title, card.text or "" }, "|") or ""
end

--- Reads the road in slices; `changed`, which Panoramica gives once, is called
--- when its card says something else.
function Bis:renew(changed)
    local core = self.core
    self.changed = changed or self.changed
    local now = core.platform:time() or 0
    if self.asked and now >= self.asked and now < self.asked + 10 and self.character == core.character then
        return
    end
    self.asked = now
    core.slices:run("bis", function()
        if core:ready() then
            addon.Squads.of(core):advance({ core.character }, core.platform:time() or 0)
            addon.breathe()
            self:read()
        end
    end, function()
        self.character = core.character
        local said = sign(self:card())
        if said ~= self.said then
            self.said = said
            if self.changed then
                self.changed()
            end
        end
    end)
end
