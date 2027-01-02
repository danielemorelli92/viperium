local _, addon = ...
-- The rows on an item of the game: what it is worth for the player, with the number
-- of the pages of the addon, and whether it is one of the best pieces of the build.
-- The client draws a tooltip again several times a second: a piece is compared
-- once, and its words are kept until something they depend on changes.
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
local Loot, Owned, Upgrade = addon.DungeonLoot, addon.OwnedGear, addon.Upgrade
local Suggestions = addon.UpgradeSuggestions
local Gain = {}
Gain.__index = Gain
addon.GainTooltip = Gain

-- Grey and white pieces say nothing, pieces kept at most, seconds before one the
-- client is still loading is asked again.
local UNCOMMON, most, again = 2, 400, 0.5

function Gain.new(core)
    return setmetatable({ core = core, known = {}, count = 0, made = 0 }, Gain)
end

-- What a new piece is compared with, nil while it is not known. Everything kept
-- goes when the equipment, the level, the build or the pieces owned are others.
function Gain:stand(service, member)
    local profiles = self.core.profiles
    if profiles and (profiles.equipmentComparisonPending or profiles.buildTransition) then
        return nil
    end
    -- The builds are those of the loot: one reading for the pages and for this.
    local upgrades = addon.DungeonUpgrades.of(self.core)
    upgrades:follow(service, member)
    local builds = upgrades:currentBuilds(service, member)
    if not builds then
        return nil
    end
    local held, bags = Owned.list(service), service:wornBagRevision()
    if self.builds ~= builds or self.held ~= held.key or self.bags ~= bags then
        local chosen = builds.selection
        local worn = service:loadout(member, nil, nil, nil, chosen)
        if not worn or not worn.equipment then
            return nil
        end
        self.builds, self.held, self.bags = builds, held.key, bags
        self.revision = service.personalRevision
        self.known, self.count = {}, 0
        -- As in Equipaggiamento: a copy in the bags may go beside the worn one.
        self.worn = addon.copy(worn)
        self.worn.copies = true
        self.pieces = addon.PreRaid.mine(self.core, chosen)
    end
    return builds, held
end

local function find(list, item)
    for _, row in ipairs(list) do
        if Upgrade.sameItem(row.item or row, item) then
            return row
        end
    end
end

-- Whether a comparison says for sure that the piece is worth less: as for a gain
-- (Upgrade.isRecommendation), a generic build is no doubt and a missing value is.
local function less(result)
    if not result or result.delta >= 0 or result.deltaPartial or result.buildTransitionPartial then
        return false
    end
    local eligible = result.eligibility
    return result.comparisonMetric == "capacity"
        or eligible ~= nil and eligible.state == "known" and eligible.value == true
end

-- A piece of one of the best sets of the player is not worse than "the own one".
local function inSet(builds, item)
    for _, loadout in pairs({
        builds.loadout or builds.active or false,
        builds.second and builds.second.loadout or false,
        builds.other and builds.other.loadout or false,
    }) do
        if loadout and Upgrade.isWorn(item, loadout.equipment) then
            return true
        end
    end
    return false
end

-- A piece of the bags or of the bank, against what is worn: the numbers of
-- Equipaggiamento.
function Gain:owned(service, builds, row, item)
    local chosen = builds.selection
    local ready = find((Owned.toWear(self.core, chosen)), item)
    local result, reason = ready and ready.result, nil
    if not result then
        self.made = self.made + 1
        result, reason = Suggestions.measure(service, row.link or row.id, self.worn)
    end
    local verdict = { reason = reason }
    if ready or Suggestions.positive(service, result, chosen) then
        verdict.result = result
        verdict.label = builds.second and builds.label or nil
    else
        verdict.less = less(result) and not inSet(builds, item)
    end
    return verdict
end

-- Any other piece, against the best owned ones: the numbers of the loot.
function Gain:other(service, builds, input)
    local worse, unsure, reason = false, false, nil
    local watched = setmetatable({
        measure = function(_, query, loadout)
            self.made = self.made + 1
            local result, why, candidate = service:measure(query, loadout)
            if less(result) then
                worse = true
            elseif result or why ~= "upgradeArmorMismatch" then
                unsure = true
            end
            reason = not result and (reason or why) or reason
            return result, why, candidate
        end,
    }, { __index = service })
    local row, pending = Loot.value(input, watched, builds)
    if row then
        local dual = builds.second and row.kind ~= "role"
        return {
            result = row.comparisonResult,
            role = row.role,
            label = dual and Loot.note(row, true) or nil,
        }
    end
    return { less = worse and not unsure, reason = pending and "upgradeLoading" or reason }
end

local Presentation = addon.ComparisonPresentation
local nothing = Presentation.percent(0)
local function words(verdict)
    local value = verdict.result and Presentation.brief(verdict.result)
    if value == nothing then
        -- A gain too small to be written.
        return nil
    elseif not value then
        return verdict.less and L.gainRows.less or nil
    elseif verdict.role then
        return L.activityLootRole:format(verdict.role) .. " " .. value
    end
    return verdict.label and verdict.label .. " " .. value or value
end

function Gain:compare(service, builds, held, input, id)
    local item = { id = id, link = input }
    if Upgrade.isWorn(item, self.worn.equipment) then
        return { bis = self.pieces[id] }
    end
    local own = find(held, item)
    local verdict = own and self:owned(service, builds, own, item) or self:other(service, builds, input)
    local out = verdict.reason == "upgradeLoading" or verdict.reason == "upgradeIneligible"
    local text = words(verdict)
    return {
        text = text,
        tone = verdict.role and "role" or verdict.result and "gain" or "less",
        percent = verdict.result and verdict.result.gainPercent or nil,
        bis = not verdict.less and not out and self.pieces[id] or nil,
        pending = verdict.reason == "upgradeLoading",
        -- What an item that arrives may still complete.
        open = not text or nil,
    }
end

--- What is known of an item: { text, tone ("gain", "role" or "less"), percent, bis }. In a
--- fight only what was known before.
function Gain:read(link, id)
    local core = self.core
    local service, member = core.upgrades, core.roster and core.roster.members[core.character]
    if not service or not member then
        return nil
    end
    local linked, variant = addon.Order.item(link)
    local key = linked == id and variant or "item:" .. id
    if core.platform:inCombat() then
        return self.revision == service.personalRevision and self.known[key] or nil
    end
    local builds, held = self:stand(service, member)
    if not builds then
        return nil
    end
    local entry, arrivals, now = self.known[key], service.arrivalRevision or 0, core.platform:time() or 0
    if
        entry
        and (not entry.open or entry.arrivals == arrivals)
        and (not entry.pending or now - entry.at < again)
    then
        return entry
    end
    if not entry then
        if self.count >= most then
            self.known, self.count = {}, 0
        end
        self.count = self.count + 1
    end
    entry = self:compare(service, builds, held, linked == id and link or id, id)
    entry.arrivals, entry.at = arrivals, now
    self.known[key] = entry
    return entry
end

local tones = { gain = "successText", role = "text", less = "muted" }

function Gain:describe(tooltip, link, id)
    local core = self.core
    if addon.releaseBlocked or not core:ready() or core.settings.gainRows == false then
        return
    end
    local facts = addon.DungeonCatalogue.itemFacts(core.platform, id)
    if not facts or not facts.invType or (Theme.itemQuality(id) or 0) < UNCOMMON then
        return
    end
    local entry = self:read(link, id)
    local gold, text = colors.goldTitle, colors.text
    if entry and entry.text then
        local tone = colors[tones[entry.tone]]
        tooltip:AddDoubleLine(
            L.gainRows.you,
            entry.text,
            gold[1],
            gold[2],
            gold[3],
            tone[1],
            tone[2],
            tone[3]
        )
    end
    if entry and entry.bis and addon.BisRoad.open(core) then
        local list = L.gainRows.lists[entry.bis]
        tooltip:AddDoubleLine(L.bisRoad, list, gold[1], gold[2], gold[3], text[1], text[2], text[3])
    end
end
