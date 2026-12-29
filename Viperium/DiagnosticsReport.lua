local _, addon = ...
-- The report that Diagnostica copies, one topic for each function: what this
-- client has read, to be compared with what the addon expects. Debug builds.
local L = addon.L
local Report = {}
addon.DiagnosticsReport = Report

local function heading(lines)
    local version = addon.version
    if not addon.Profile.validText(version, 32) then
        version = L.diagnosticsUnknownVersion
    end
    local tree = addon.privateCollaudoTree
    if type(tree) ~= "string" or #tree ~= 40 or not tree:match("^[0-9a-f]+$") then
        tree = L.diagnosticsUnavailable
    end
    lines[#lines + 1] = L.diagnosticsExportTitle .. " | Viperium " .. version .. " | Tree: " .. tree
end

-- Met, unmet and unknown requirements of a recipe, as they were read.
local function requirementCounts(observation)
    if not observation or observation.listKnown ~= true or type(observation.values) ~= "table" then
        return "list=unknown met=NA unmet=NA unknown=NA"
    end
    local met, unmet, unknown = 0, 0, 0
    for _, requirement in ipairs(observation.values) do
        if requirement.met == true then
            met = met + 1
        elseif requirement.met == false then
            unmet = unmet + 1
        else
            unknown = unknown + 1
        end
    end
    return ("list=known met=%d unmet=%d unknown=%d"):format(met, unmet, unknown), true
end

local function captures(core)
    local activities = core.activities
    if not activities or core.character == nil then
        return nil
    end
    return type(activities.professionCaptures) == "function" and activities:professionCaptures()
        or activities.professionOwner == core.character and activities.professionRecipes
        or nil
end

-- Leatherworking and Skinning, and the recipe whose requirements are checked.
local function professions(core, profile, lines)
    local known = profile and profile.professions
    local rows, removed = known and known.values, known and known.removed
    local function unlearned(id)
        return type(removed) == "table" and removed[id] == true
    end
    local function status(id)
        if unlearned(id) then
            return "UNLEARNED"
        end
        for _, row in pairs(type(rows) == "table" and rows or {}) do
            if row.id == id then
                return ("rank=%s maximum=%s"):format(
                    tostring(row.rank or "UNKNOWN"),
                    tostring(row.maximum or "UNKNOWN")
                )
            end
        end
        return "UNKNOWN"
    end
    lines[#lines + 1] = "PROF_SKILL 165 | " .. status(165)
    lines[#lines + 1] = "PROF_SKILL 393 | " .. status(393)

    local captured = captures(core)
    local observed = not unlearned(165) and type(captured) == "table" and type(captured[165]) == "table"
    lines[#lines + 1] = "PROF_RECIPES 165 | " .. (observed and "OBSERVED_TRACE" or "UNTESTED")
    local trace, observation = "not_captured", nil
    for _, recipe in ipairs(observed and captured[165].recipes or {}) do
        if recipe.id == 1255081 then
            trace, observation = "not_observed", recipe.requirementObservation
            break
        end
    end
    local counts, listed = requirementCounts(observation)
    trace = listed and "historical" or trace
    lines[#lines + 1] = "PROF-01 | trace=" .. trace .. " " .. counts .. " current=unverified"
end

-- Whether a visible result was corrected by a second revision. Nil when the
-- first results do not say it: an entry out of the rules, or too many.
local function pointRevision(guild)
    local results, ledger, history = guild.competitionResults, guild.pointLedger, guild.pointRevisions
    if type(results) ~= "table" or type(ledger) ~= "table" or history ~= nil and type(history) ~= "table" then
        return nil
    end
    local seen, recorded, count = false, false, 0
    for key, result in pairs(results) do
        count = count + 1
        if count > 32 or type(result) ~= "table" then
            return nil
        end
        if result.hidden ~= true then
            local entries = ledger[key]
            if result.hidden ~= false or type(entries) ~= "table" or next(entries) == nil then
                return nil
            end
            seen = true
            local revisions = history and history[key]
            if revisions ~= nil and type(revisions) ~= "table" then
                return nil
            end
            if revisions and next(revisions) ~= nil then
                local first = revisions[1]
                if type(first) ~= "table" or first.eventKey ~= key or first.revision ~= 2 then
                    return nil
                end
                recorded = true
            end
        end
    end
    return seen and (recorded and "recorded" or "none_observed") or nil
end

local function points(core, lines)
    local guild = type(core.guild) == "table" and core.guild or nil
    local totals = guild and guild.pointTotals
    local cache = guild and (totals == nil and "absent" or type(totals) == "table" and "present") or "unknown"
    lines[#lines + 1] = ("POINTS-01 | revision=%s cache=%s recalculation=unverified"):format(
        guild and pointRevision(guild) or "unknown",
        cache
    )
end

local function battlegrounds(core, lines)
    local seen = core.bgAutoDiagnostic
    if type(seen) ~= "table" then
        lines[#lines + 1] = "BG-AUTO-01 | capture=not_captured attribution=unverified"
        return
    end
    local function hook(accepted)
        return accepted and "accepted" or "unavailable"
    end
    local function count(accepted, value)
        if not accepted then
            return "NA"
        end
        return value == 255 and "255+" or tostring(value)
    end
    lines[#lines + 1] = (
        "BG-AUTO-01 | capture=session complete_hook=%s complete_callbacks=%s "
        .. "reward_hook=%s reward_callbacks=%s honor_callbacks=%s reward_unknown=%s attribution=unverified"
    ):format(
        hook(seen.completeHook),
        count(seen.completeHook, seen.complete),
        hook(seen.rewardHook),
        count(seen.rewardHook, seen.reward),
        count(seen.rewardHook, seen.honor),
        count(seen.rewardHook, seen.unknown)
    )
end

local function readings(core, lines)
    if core.preload then
        local cache = addon.ReadCache
        lines[#lines + 1] = core.preload:diagnostic()
        lines[#lines + 1] = ("read cache | items=%d hits=%d stored=%d names=%d"):format(
            cache.itemCount(core),
            cache.stats.itemHits,
            cache.stats.itemStores,
            cache.stats.nameHits
        )
    end
    if core.platform and type(core.platform.read) == "function" and addon.UpgradeReader then
        local ok, line = pcall(addon.UpgradeReader.defenseReadout, core.platform)
        if ok and line then
            lines[#lines + 1] = line
        end
    end
end

local function equipment(ui, profile, lines)
    lines[#lines + 1] = "Equipaggiamento · Per me"
    if ui.upgrades then
        ui.upgrades:appendPersonalDiagnostic(lines, profile)
    else
        lines[#lines + 1] = "snapshot=not_captured"
        addon.UpgradeSuggestions.appendPilotDiagnostic(lines)
    end
end

-- Every fact the code still assumes about Forever, last.
local function probe(core, lines)
    if not addon.ForeverProbe then
        return
    end
    local facts = {}
    if not pcall(addon.ForeverProbe.append, core, facts) then
        facts = { "PROBE header | error" }
    end
    for _, line in ipairs(facts) do
        lines[#lines + 1] = line
    end
end

--- Writes the report and opens it in the window to copy from.
function Report.show(ui)
    local core, lines = ui.core, {}
    heading(lines)
    addon.RewardEquipmentView.appendEquipmentChecks(core, lines)
    local profile = core.profiles:localProfile(core.character)
    professions(core, profile, lines)
    lines[#lines + 1] = addon.ProfileReader.dualSpecDiagnostic(core.platform)
    points(core, lines)
    battlegrounds(core, lines)
    readings(core, lines)
    equipment(ui, profile, lines)
    local crafting = addon.RewardRecipeMaterialsView
    if crafting and crafting.farmingDiagnostic then
        lines[#lines + 1] = crafting.farmingDiagnostic(core, profile, ui.rewardRecipeMaterials)
    end
    addon.LiveChecks.appendLocalSummary(lines, _G.ViperiumTestReport)
    probe(core, lines)
    addon.DebugLog.showReport(table.concat(lines, "\n"), L.liveChecksCopy)
end
