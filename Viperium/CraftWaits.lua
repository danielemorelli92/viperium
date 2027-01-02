local _, addon = ...
local L = addon.L
-- The crafts that can be made once every few days: transmutes, Mooncloth and any
-- other for which the game gives a wait of hours. The wait is read while the
-- player has the window of their own profession open, never by opening it, and
-- kept as the time of the server when the craft is ready again.
--
-- profile.waits = { [recipe] = { skill, ready, at, told } }: `ready` no later than
-- `at`, when it was read, says that it had no wait. Of these a registered artisan
-- shares `combat.waits` = { [recipe] = ready }, in lines of the profile of their own.
local Waits = {}
Waits.__index = Waits
addon.CraftWaits = Waits

local DAY = 86400
-- Recipes shared at most: as many lines of the profile.
Waits.limit = 20
-- A wait shorter than this is not worth a word, one longer is not a wait.
local least, longest = 3600, 31 * DAY
-- Two readings of the same wait differ by less than this.
local same = 300
-- Recipes looked at in one beat, and seconds after a change of the window: the
-- client starts the wait a moment after the craft.
local slice, settle = 40, 1

function Waits.of(core)
    if not core.craftWaits or core.craftWaits.core ~= core then
        core.craftWaits = setmetatable({ core = core }, Waits)
    end
    return core.craftWaits
end

--- Seconds before a recipe can be made again, 0 when it can be made now. Nil when
--- the client does not say, or keeps it secret.
function Waits.remaining(platform, recipe)
    local trades = platform.api.C_TradeSkillUI
    local method = trades and trades.GetRecipeCooldown
    if type(method) ~= "function" then
        return nil
    end
    local ok, wait, _, charges = pcall(method, recipe)
    local secret = platform.api.issecretvalue
    if not ok or secret and (secret(wait) or secret(charges)) then
        return nil
    elseif wait == nil or type(charges) == "number" and charges > 0 then
        return 0
    end
    return type(wait) == "number" and wait >= 0 and wait <= longest and wait or nil
end

local function ownProfile(core)
    return core.profiles:localProfile(core.character)
end

--- The window of a profession opened, or something in it changed.
function Waits:changed(opened)
    local now = self.core.platform:time()
    if now then
        self.due, self.whole = now + settle, self.whole or opened or nil
    end
end

function Waits:closed()
    self.due, self.whole, self.scan = nil, nil, nil
end

-- The recipes to look at: all of them when the window opens, then only those
-- known to have a wait.
local function begin(self, profile)
    local held, scan = profile.waits or {}, {}
    for skill, group in pairs(type(profile.recipes) == "table" and profile.recipes or {}) do
        for recipe in pairs(group.values) do
            if self.whole or held[recipe] or addon.RecipeOffers.cooldowns[recipe] then
                scan[#scan + 1] = { recipe, skill }
            end
        end
    end
    self.scan, self.due, self.whole = scan, nil, nil
end

local function keep(profile, recipe, skill, wait, at)
    local held = type(profile.waits) == "table" and profile.waits or {}
    local row = held[recipe]
    if wait == 0 then
        -- An answer given before the client is ready must not end a wait.
        if row or not addon.RecipeOffers.cooldowns[recipe] then
            return
        end
        held[recipe] = { skill = skill, ready = at, at = at, told = true }
    elseif wait >= least or row then
        local ready = math.floor(at + wait)
        if row and math.abs(row.ready - ready) < same then
            return
        end
        held[recipe] = { skill = skill, ready = ready, at = at }
    end
    profile.waits = next(held) and held or nil
end

local function read(self, profile, at)
    local platform, scan = self.core.platform, self.scan
    for _ = 1, slice do
        local entry = table.remove(scan)
        if not entry then
            self.scan = nil
            return
        end
        local recipe, skill = entry[1], entry[2]
        if addon.RecipeReader.learnedState(platform, skill, recipe) then
            local wait = Waits.remaining(platform, recipe)
            if wait then
                keep(profile, recipe, skill, wait, at)
            end
        end
    end
end

-- What a recipe makes, as the player calls it.
local function productName(core, entry)
    local item = entry.output and addon.Profile.id(entry.output.item)
    return item and addon.NameCatalog.itemName(core.platform, item) or addon.GameNames.recipe(entry.name)
end

-- Says once that a wait is over, also when it ended while the player was away, and
-- forgets the recipes that the character lost.
local function announce(core, profile, at)
    for recipe, row in pairs(type(profile.waits) == "table" and profile.waits or {}) do
        local group = type(profile.recipes) == "table" and profile.recipes[row.skill]
        local entry = group and group.values[recipe]
        if not entry then
            profile.waits[recipe] = nil
        elseif not row.told and at >= row.ready then
            row.told = true
            core:notify(
                "noticeCraftReady",
                false,
                L.craftWaits.again:format(productName(core, entry)),
                ("wait:%d:%d"):format(recipe, row.ready),
                "crafting",
                nil,
                row.ready
            )
        end
    end
end

-- What is shared: the waits of the professions in which the player is registered.
local function share(core, profile, at)
    local combat = profile.combat
    if type(combat) ~= "table" or not combat.observedAt then
        return
    end
    local wanted, count = {}, 0
    for recipe, row in pairs(type(profile.waits) == "table" and profile.waits or {}) do
        if count < Waits.limit and core.crafting:registered(core.character, row.skill) then
            wanted[recipe], count = row.ready, count + 1
        end
    end
    local held = type(combat.waits) == "table" and combat.waits or {}
    local changed = false
    for recipe, ready in pairs(wanted) do
        changed = changed or held[recipe] ~= ready
    end
    for recipe in pairs(held) do
        changed = changed or not wanted[recipe]
    end
    if changed then
        combat.waits = count > 0 and wanted or nil
        core.profiles:publishCombat(combat, at)
        core.crafting:invalidateCatalogue()
    end
end

function Waits:tick(now)
    local core = self.core
    if core.platform:inCombat() or not core:verified() then
        return
    end
    local due = self.due and now >= self.due
    if not due and not self.scan and now < (self.nextLook or 0) then
        return
    end
    local profile, at = ownProfile(core), core.platform:serverTime()
    if not profile or not at then
        return
    end
    if due then
        begin(self, profile)
    end
    if self.scan then
        read(self, profile, at)
    end
    if not self.scan then
        self.nextLook = now + 5
        announce(core, profile, at)
        share(core, profile, at)
    end
end

-- In the profile ------------------------------------------------------------------

--- The lines of the profile: { recipe, ready }, always in the same order.
function Waits.pack(waits)
    local rows = {}
    for recipe, ready in pairs(type(waits) == "table" and waits or {}) do
        rows[#rows + 1] = { recipe, ready }
    end
    table.sort(rows, function(a, b)
        return a[1] < b[1]
    end)
    for index = #rows, Waits.limit + 1, -1 do
        rows[index] = nil
    end
    return rows
end

--- A line that came from another client, into its `combat`.
function Waits.add(combat, text, now)
    local recipe, ready = (text or ""):match("^(%d+):(%d+)$")
    recipe, ready = tonumber(recipe), tonumber(ready)
    if addon.isInteger(recipe, 1, 4294967295) and addon.isInteger(ready, 1, now + longest) then
        combat.waits = combat.waits or {}
        combat.waits[recipe] = ready
    end
end

-- In Artigianato --------------------------------------------------------------------

--- When a member can make a recipe again; nil when nobody read it.
function Waits.ready(core, guid, recipe)
    local profile = recipe and core.profiles:memberProfile(guid)
    if not profile then
        return nil
    elseif guid == core.character then
        local row = type(profile.waits) == "table" and profile.waits[recipe]
        return row and row.ready or nil
    end
    local waits = type(profile.combat) == "table" and profile.combat.waits
    return type(waits) == "table" and waits[recipe] or nil
end

--- "pronto", "tra 2 giorni", "tra 5 ore".
function Waits.words(ready, at)
    local words, left = L.craftWaits, ready - at
    if left <= 0 then
        return words.ready
    elseif left > DAY then
        return words.days:format(math.ceil(left / DAY))
    end
    local hours = math.ceil(left / 3600)
    return hours == 1 and words.hour or words.hours:format(hours)
end

--- The place of a member among the makers of a recipe, and the words for it: who can
--- make it now first, then who can sooner, then who was not read.
function Waits.place(core, guid, recipe)
    local at, ready = core.platform:serverTime(), Waits.ready(core, guid, recipe)
    if not at or not ready then
        return math.huge
    end
    return math.max(at, ready), Waits.words(ready, at)
end

--- What to say under the makers of a recipe: how many are ready, or when the first
--- will be. Nil when none of them was read.
function Waits.line(core, makers, recipe)
    local at, ready, soonest = core.platform:serverTime(), 0, nil
    if not at then
        return nil
    end
    for _, maker in ipairs(makers or {}) do
        local time = Waits.ready(core, maker.guid, recipe)
        if time then
            ready = ready + (time <= at and 1 or 0)
            soonest = math.min(soonest or time, time)
        end
    end
    if not soonest then
        return nil
    elseif #makers > 1 and ready > 0 then
        return addon.Widgets.counted(L.craftWaits.some, ready)
    end
    return Waits.words(soonest, at)
end
