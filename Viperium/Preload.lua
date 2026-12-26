local _, addon = ...
local L = addon.L
-- The login preload: after PLAYER_ENTERING_WORLD the long reads of the
-- addon run in the background, before the window is first opened, so the
-- pages open on data that is already there. Steps run in order, one slice
-- per frame within a frame budget, and pause in combat. Every step has a
-- timeout: a reply the client never sends (an item, a roster) marks that
-- step "partial" and the preload goes on; the whole preload has a cap too.
-- What a partial step left out keeps loading the usual way (the pages show
-- it as updating).
local Preload = {}
Preload.__index = Preload
addon.Preload = Preload

-- Active (out of combat) seconds for the whole preload: the loading screen
-- stays until the preload is over (3.2.4), so this cap and the step
-- timeouts are what bound it when a server reply never comes. 75 s since
-- 3.3.1 (was 60): the equipment step now runs the Per me search to its end.
Preload.cap = 75
-- Milliseconds of work per frame across steps.
Preload.frameBudget = 6
-- Once the equipment step is over, its Per me scan goes on in the
-- background (during the later steps and after the preload), one slice per
-- frame out of combat: a pass the step left unfinished, the follow-up pass
-- for items it waited on that arrive, and the bounded retries. It stops
-- when the scan is settled or the page takes it over, after at most this
-- many active seconds.
Preload.backgroundCap = 90
-- Item data requests per frame of the reputations step.
Preload.requestBatch = 16
-- Active seconds the reputations step waits for reward names.
Preload.nameWait = 5

local function ready(core)
    return core:ready()
end

-- Steps: key, label, timeout (active seconds) and run(preload, step, now),
-- which returns "done", "partial" or "skipped" when the step is over.
local definitions = {
    {
        key = "roster",
        label = "loadingStepRoster",
        timeout = 15,
        run = function(preload)
            local core = preload.core
            if ready(core) then
                return "done"
            end
            if
                core.release.blocked
                or core.issue
                or core.state == "denied"
                or core.reason == "needsHash"
                or core.reason == "hashUnavailable"
            then
                return "skipped"
            end
        end,
    },
    {
        key = "orders",
        label = "preloadStepOrders",
        timeout = 5,
        run = function(preload, _, now)
            local core = preload.core
            if not ready(core) then
                return "skipped"
            end
            -- Orders, calendar and groups start with the guild channel.
            if core.sync then
                core.crafting:data(false)
                -- Equipaggiamento › In gilda asks the guild for its offers
                -- now, not when the page opens (it waited three seconds for
                -- the replies on an empty list).
                core.gearOffers:touch(now)
                return "done"
            end
        end,
    },
    {
        key = "profile",
        label = "preloadStepProfile",
        timeout = 6,
        run = function(preload, step)
            local core = preload.core
            if not ready(core) then
                return "skipped"
            end
            if not step.primed then
                step.primed = true
                -- Saved profession reads and the reputation plan.
                core.activities:professionCaptures()
                addon.ReputationGuide.read(core)
            end
            local profiles = core.profiles
            if profiles.buildSnapshot and not profiles.buildTransition then
                return "done"
            end
            -- The client could not confirm a build: the pages say so.
            if step.active >= 3 and profiles.buildStatus ~= "pending" and profiles.buildStatus ~= nil then
                return "partial"
            end
        end,
    },
    {
        key = "catalogue",
        label = "preloadStepCatalogue",
        timeout = 5,
        run = function(preload, step)
            local core = preload.core
            if not step.job then
                -- The faces of the bosses load by themselves from here on.
                addon.BossPortrait.prepare(core)
                local platform = core.platform
                step.job = coroutine.create(function()
                    local count = 0
                    return addon.DungeonCatalogue.prepareSlots(platform, function()
                        count = count + 1
                        if count % 150 == 0 then
                            coroutine.yield()
                        end
                    end)
                end)
            end
            local ok, prepared = coroutine.resume(step.job)
            if not ok then
                if addon.DebugLog then
                    addon.DebugLog.capture(prepared, true)
                end
                return "partial"
            end
            if coroutine.status(step.job) == "dead" then
                return prepared and "done" or "partial"
            end
        end,
    },
    {
        key = "equipment",
        label = "preloadStepEquipment",
        -- Sized for the owner's data (about 400 catalogue reads, slow
        -- reads, items that never arrive): the first pass and the follow-up
        -- for the items that arrive end here, so Per me opens on its final
        -- list (3.3.1, was 10 s).
        timeout = 30,
        run = function(preload, step, now)
            local core = preload.core
            if not ready(core) or not addon.pageAvailable("upgrades") then
                return "skipped"
            end
            local service, profiles = core.upgrades, core.profiles
            if service.preloadAdopted then
                -- The page opened and took the scan over.
                local scan = service.preloadAdoptedScan
                return scan and scan.rows and not scan.worker and "done" or "partial"
            end
            if profiles.buildTransition or not profiles.buildSnapshot then
                -- The scan waits for the build like the page does.
                return step.active >= 6 and "partial" or nil
            end
            local scan = addon.UpgradeSuggestions.inventory(service, service.preloadScan, now, true, nil)
            scan.fromPreload = true
            service.preloadScan = scan
            step.started = step.started or now
            if scan.worker or not scan.rows then
                return nil
            end
            -- The first pass is over; follow-up passes read the items it
            -- waited on that arrived meanwhile, while the client still
            -- answers. Arrivals of other reads never start one.
            if not scan.rows.pending then
                return "done"
            end
            local Suggestions = addon.UpgradeSuggestions
            if
                Suggestions.arrivalsSame(scan, service)
                and now - (scan.finishedAt or now) >= Suggestions.followUpLatest
            then
                -- Nothing more is coming: the list is final, what the client
                -- never answered stays pending (the bounded retries go on
                -- in the background, with the list on screen).
                return "done"
            end
        end,
    },
    {
        key = "activities",
        label = "preloadStepActivities",
        timeout = 12,
        run = function(preload)
            local core = preload.core
            if not ready(core) then
                return "skipped"
            end
            local snapshot, loading = core.activities:snapshot()
            if snapshot and not loading then
                return "done"
            end
        end,
    },
    {
        -- The recipe catalogues of the character's professions (Ricette
        -- mancanti), then the recipes in the bags, the bank and on the
        -- board. Saved reads (ReadCache) make a later login a local pass;
        -- what a timeout leaves out the page goes on reading.
        key = "recipes",
        label = "preloadStepRecipes",
        timeout = 20,
        run = function(preload, _, now)
            local core = preload.core
            local recipes = core.recipes
            if not ready(core) or not recipes then
                return "skipped"
            end
            local over, complete = recipes.checklist:preload(now)
            if over == nil then
                return "skipped"
            end
            if over then
                -- The guild offers probe, if the channel was not ready
                -- for the orders step (at most one every 90 s).
                core.gearOffers:touch(now)
                recipes:inventory("bags")
                recipes:inventory("bank")
                for _, kind in ipairs({ "bags", "O", "W" }) do
                    recipes:find(kind)
                end
                -- Items the client never answered stay "da verificare".
                return complete and "done" or "partial"
            end
        end,
    },
    {
        -- Reputazioni: the names of the rewards the Ricompense "Per me" list
        -- and the faction detail show (saved in ReadCache for the next
        -- logins), then the comparison of the wearable rewards with the gear,
        -- for the Home reputation items, and the pictures of the page. Afterwards Core:tick keeps the
        -- comparison current in the background.
        key = "reputations",
        label = "preloadStepReputations",
        timeout = 8,
        run = function(preload, step)
            local core = preload.core
            if not ready(core) then
                return "skipped"
            end
            local guide = addon.ReputationGuide
            local rows, context = guide.read(core)
            if not rows then
                return "skipped"
            end
            local platform = core.platform
            if not step.names then
                step.names, step.asked = {}, {}
                local seen = {}
                for _, status in ipairs(rows) do
                    for _, section in ipairs((guide.rewardSections(status.faction, context, true))) do
                        for _, entry in ipairs(section.rows) do
                            if not seen[entry.item] then
                                seen[entry.item] = true
                                step.names[#step.names + 1] = entry.item
                            end
                        end
                    end
                end
            end
            -- The pictures of the page, one per frame: it opens on them.
            step.pictures = step.pictures or 0
            local pictured = step.pictures >= #rows
            if not pictured then
                step.pictures = step.pictures + 1
                local file = addon.Art.reputationFile(rows[step.pictures].faction.id)
                if file then
                    addon.Art.keep(file)
                end
            end
            -- Names: what is not known yet is asked for, a batch per frame.
            local items, asked, left = platform.api.C_Item, 0, {}
            for _, id in ipairs(step.names) do
                -- A name saved at an earlier login asks the client nothing.
                if not addon.ReadCache.name("item", id) and not addon.NameCatalog.itemName(platform, id) then
                    left[#left + 1] = id
                    if not step.asked[id] and asked < Preload.requestBatch then
                        step.asked[id], asked = true, asked + 1
                        platform:read(items and items.RequestLoadItemDataByID, id)
                    end
                end
            end
            -- A name the client never sends (an ID it does not know) holds
            -- the step for `nameWait` seconds at most; the pages show it
            -- loading and ask again.
            step.names = step.active < Preload.nameWait and left or {}
            left = step.names
            -- The comparison, within what is left of the frame budget.
            local gains = core.reputationGains
            local pending = gains:pending(context)
            if pending then
                local timer = platform.api.debugprofilestop
                local spent = platform:read(timer)
                local share = spent
                    and preload.frameStarted
                    and Preload.frameBudget - (spent - preload.frameStarted)
                gains:step(rows, context, 40, math.max(1, share or Preload.frameBudget))
                pending = gains:pending(context)
            end
            if pending == nil and step.active >= 6 then
                -- The gear is still being read: Core:tick finishes the pass.
                return "partial"
            end
            if not pending and #left == 0 and pictured then
                return "done"
            end
        end,
    },
}
Preload.definitions = definitions
local equipmentOrder = 0
for index, definition in ipairs(definitions) do
    definition.order = index
    if definition.key == "equipment" then
        equipmentOrder = index
    end
end

function Preload.new(core)
    local steps = {}
    for index, definition in ipairs(definitions) do
        steps[index] = { definition = definition, state = "todo", active = 0 }
    end
    return setmetatable({ core = core, steps = steps, index = 1, active = 0 }, Preload)
end

--- Starts the preload once per session (the first PLAYER_ENTERING_WORLD).
function Preload:start()
    if self.started then
        return
    end
    local now = self.core.platform:time()
    if not now then
        return
    end
    self.started, self.lastPump = now, now
    self.steps[1].state = "active"
end

function Preload:running()
    return self.started ~= nil and not self.finished
end

-- The unfinished Per me scan the preload hands over, if any.
local function unfinishedScan(core)
    local service = core.upgrades
    local scan = service and not service.preloadAdopted and service.preloadScan
    return scan and (scan.worker ~= nil or scan.rows == nil) and scan or nil
end

-- The Per me scan of the equipment step while it still has work: a pass
-- running, a follow-up for items it waited on that arrived, or a retry due.
local function unsettledScan(core)
    local scan = unfinishedScan(core)
    if scan then
        return scan
    end
    local service = core.upgrades
    scan = service and not service.preloadAdopted and service.preloadScan
    if
        scan
        and scan.rows
        and scan.rows.pending
        and (scan.retry or not addon.UpgradeSuggestions.arrivalsSame(scan, service))
    then
        return scan
    end
end

--- Whether the preload has nothing left to do: finished, and no scan of
--- the equipment step going on in the background.
function Preload:idle()
    if not self.finished then
        return false
    end
    return self.backgroundOver == true or unsettledScan(self.core) == nil
end

-- One background slice of the scan of the equipment step: a timed-out step
-- leaves a resumable scan, never a frozen one, and the follow-up passes and
-- retries run here too, so the page opens on a settled list.
function Preload:continueScan(now, elapsed)
    local core = self.core
    local scan = unsettledScan(core)
    if not scan or self.backgroundOver then
        return
    end
    if core.release.blocked or not ready(core) or self:inCombat() then
        return
    end
    self.backgroundActive = (self.backgroundActive or 0) + elapsed
    if self.backgroundActive >= Preload.backgroundCap then
        self.backgroundOver = true
        return
    end
    local profiles = core.profiles
    if profiles.buildTransition or not profiles.buildSnapshot then
        return
    end
    local service = core.upgrades
    local ok, result = pcall(addon.UpgradeSuggestions.inventory, service, scan, now, true, nil)
    if not ok then
        if addon.DebugLog then
            addon.DebugLog.capture(result, true)
        end
        self.backgroundOver = true
        return
    end
    if not service.preloadAdopted then
        service.preloadScan = result
    end
end

function Preload:inCombat()
    local platform = self.core.platform
    return platform:inCombat() or platform:read(platform.api.UnitAffectingCombat, "player") == true
end

function Preload:advance(state)
    local step = self.steps[self.index]
    step.state = state
    step.finishedAt = self.active
    self.index = self.index + 1
    local following = self.steps[self.index]
    if following then
        following.state = "active"
    else
        self:finish()
    end
end

function Preload:finish(reason)
    if self.finished then
        return
    end
    for index = self.index, #self.steps do
        local step = self.steps[index]
        if step.state == "todo" or step.state == "active" then
            step.state = "partial"
        end
    end
    self.index = #self.steps + 1
    self.finished, self.reason = self.core.platform:time() or self.started, reason
    -- An unfinished Per me pass stays on the service and goes on in the
    -- background (Preload:continueScan) until the page takes it over and
    -- continues it (Service:takePreloadScan).
    if self.onFinish then
        self.onFinish()
    end
end

--- One frame of work: the current step runs a slice, then the next steps as
--- long as the frame budget lasts. Nothing runs in combat.
function Preload:pump()
    local core = self.core
    local platform = core.platform
    if self.finished then
        local now = platform:time()
        if now then
            local elapsed = math.max(0, math.min(1, now - (self.lastPump or now)))
            self.lastPump = now
            self:continueScan(now, elapsed)
        end
        return
    end
    if not self:running() then
        return
    end
    local now = platform:time()
    if not now then
        return
    end
    -- Only out-of-combat time counts towards the timeouts.
    local elapsed = math.max(0, math.min(1, now - (self.lastPump or now)))
    self.lastPump = now
    if core.release.blocked then
        self:finish("blocked")
        return
    end
    if self:inCombat() then
        self.paused = true
        return
    end
    self.paused = nil
    self.active = self.active + elapsed
    local step = self.steps[self.index]
    if step then
        step.active = step.active + elapsed
    end
    if self.active >= Preload.cap then
        self:finish("cap")
        return
    end
    local timer = platform.api.debugprofilestop
    local started = platform:read(timer)
    self.frameStarted = started
    -- The Per me scan goes on while the later steps run.
    local current = self.steps[self.index]
    if current and (current.definition.order or 0) > equipmentOrder then
        self:continueScan(now, elapsed)
    end
    for _ = 1, #self.steps do
        step = self.steps[self.index]
        if not step then
            return
        end
        local ok, result = pcall(step.definition.run, self, step, now)
        if not ok then
            if addon.DebugLog then
                addon.DebugLog.capture(result, true)
            end
            result = "partial"
        end
        if not result and step.active >= step.definition.timeout then
            result = "partial"
        end
        if not result then
            return
        end
        self:advance(result)
        local spent = started and platform:read(timer)
        if not spent or spent - started >= Preload.frameBudget then
            return
        end
    end
end

--- Steps done (finished in any way), the total and the current label.
function Preload:progress()
    local done = 0
    for _, step in ipairs(self.steps) do
        if step.state ~= "todo" and step.state ~= "active" then
            done = done + 1
        end
    end
    local current = self.steps[self.index]
    return done, #self.steps, current and L[current.definition.label] or nil
end

--- The checklist of the loading screen.
function Preload:screenSteps()
    local rows = {}
    for index, step in ipairs(self.steps) do
        rows[index] = { label = L[step.definition.label], state = step.state }
    end
    return rows
end

--- One diagnostic line in English codes: state, active time and each step.
function Preload:diagnostic()
    local parts = {}
    for _, step in ipairs(self.steps) do
        parts[#parts + 1] = ("%s=%s"):format(step.definition.key, step.state)
    end
    local state = not self.started and "not_started" or self.finished and "finished" or "running"
    local scan = self.finished and unsettledScan(self.core)
    local background = self.backgroundOver and "capped"
        or scan and "running"
        or self.backgroundActive and "done"
        or "none"
    return ("preload | state=%s active=%.1fs%s | %s | background=%s %.1fs"):format(
        state,
        self.active,
        self.reason and (" reason=" .. self.reason) or "",
        table.concat(parts, " "),
        background,
        self.backgroundActive or 0
    )
end
