-- Runs the tests of the addon in a simulated game.
--   lua tests/run.lua                   every file of the list below
--   lua tests/run.lua calendar groups   only these files
--   lua tests/run.lua --only "a text"   only the tests with this text in their name
--   lua tests/run.lua --part 2/8        the second of eight parts (scripts/check.sh)
-- LUA_CPATH must hold the libraries of scripts/bootstrap.sh, as in check.sh.
--
-- Every file gets the same values: `addon` with all its files loaded, `World`
-- (tests/world.lua), `equal`, `test`, `copy` and the list of the addon's files.
bit = require("bit")
-- What the addon contains so that the rest goes on (addon.guard, addon.fault)
-- fails the test in which it happens.
local function strict(problem)
    error(problem, 0)
end
rawset(_G, "geterrorhandler", function()
    return strict
end)

local suites = {
    "core",
    "load_order",
    "milestone09",
    "notifications",
    "sounds",
    "crafting",
    "crafting_pages",
    "random_orders",
    "random_offers",
    "raid_roster",
    "raid_roster_page",
    "profile_exchange",
    "services",
    "profession_routes",
    "profession_pairs",
    "specializations",
    "slices",
    "faults",
    "reply_turns",
    "saved_reads",
    "auction_prices",
    "auction_purchases",
    "reputations",
    "home_advice",
    "home_finds",
    "home_waiting",
    "guides",
    "quest_tours",
    "special_quests",
    "upgrades",
    "recipes",
    "calendar",
    "calendar_series",
    "calendar_notices",
    "calendar_logins",
    "calendar_words",
    "calendar_pages",
    "random_events",
    "raid_reserves",
    "gain_tooltip",
    "gear_beside",
    "roll_hint",
    "bag_marks",
    "makers_tooltip",
    "loot_roll",
    "loot_night",
    "random_loot",
    "random_reserves",
    "groups",
    "group_offers",
    "group_search",
    "outside",
    "group_pages",
    "group_calls",
    "usage_pages",
    "activities",
    "activities_quests",
    "activities_loot",
    "dungeon_loot",
    "newcomer",
    "dungeon_guide",
    "dungeon_map_ways",
    "dungeon_quests",
    "dungeon_walk",
    "dungeon_walk_data",
    "dungeon_walk_sizes",
    "dungeon_walk_classic",
    "dungeon_walk_forever",
    "dungeon_walk_return",
    "class_guide",
    "class_quests",
    "training",
    "class_coverage",
    "pvp_builds",
    "competitions",
    "competition_catches",
    "fishing_loot",
    "competition_changes",
    "competition_recovery",
    "competition_crashes",
    "competition_points",
    "competition_prices",
    "battleground_honor",
    "tournaments",
    "tournament_links",
    "tournament_placement",
    "random_races",
    "scaglie",
    "award_log",
    "adjustments",
    "event_management",
    "security",
    "race_permissions",
    "race_hud",
    "competition_pages",
    "upgrade_evidence",
    "upgrade_profiles",
    "item_effects",
    "world_gear",
    "item_sources",
    "quest_lead",
    "quest_needs",
    "equipment_choices",
    "help_matches",
    "pre_raid",
    "raid_ready",
    "squads",
    "wishes",
    "piece_costs",
    "item_clicks",
    "upgrade_pages",
    "owned_gear",
    "guild_board",
    "entry_share",
    "raid_report",
    "random_reports",
    "raid_pages",
    "raid_report_page",
    "raid_check",
    "raid_check_page",
    "random_checks",
    "guild_diary",
    "craft_waits",
    "recruiting",
    "random_recruiting",
    "search_index",
    "search_words",
    "map_art",
    "reward_sources",
    "releases",
    "presence",
    "silence",
    "missing_files",
    "member_roles",
    "guild_copies",
    "field_data",
    "data_reports",
    "blocked_actions",
    "gamepad_wheel",
    "gamepad_pages",
    "gamepad_forms",
    "gamepad_stage",
    "gamepad_writing",
    "gamepad_boards",
    "random_gamepad",
    "gathering",
    "navigation",
    "window",
    "pointer",
    "tools_overlap",
    "guidami",
    "dungeon_entrance",
    "dungeon_share",
    "game_names",
    "terms",
    "texts",
    "desktop",
    "world_events",
    "live_check_models",
    "debug_log",
    "forever_probe",
    "live_checks",
    "ui_smoke",
}

-- One long scenario: it counts as a single test.
local scenarios = {
    ui_smoke = "the actual manifest and event entry point load with a simulated native UI",
}

local wanted, only, part, parts = {}, nil, 1, 1
do
    local index = 1
    while arg[index] do
        if arg[index] == "--only" then
            index = index + 1
            only = assert(arg[index], "--only needs a text")
        elseif arg[index] == "--part" then
            index = index + 1
            part, parts = assert(arg[index], "--part needs I/N"):match("^(%d+)/(%d+)$")
            part, parts = assert(tonumber(part), "--part needs I/N"), tonumber(parts)
        else
            wanted[#wanted + 1] = arg[index]
        end
        index = index + 1
    end
end

local addon, files = {}, {}
assert(loadfile("tests/database.lua"))()()
for line in io.lines("Viperium/Viperium.toc") do
    if line:match("%.lua$") then
        files[#files + 1] = line
        if line ~= "Main.lua" then
            assert(loadfile("Viperium/" .. line))("Viperium", addon)
        end
    end
end
addon.fault = strict
assert(addon.configuredGuildHash == nil)
local World = assert(loadfile("tests/world.lua"))(addon)

local passed, failed = 0, 0
local function equal(actual, expected, where)
    if actual ~= expected then
        error(
            ("%sexpected %s, got %s"):format(
                where and where .. ": " or "",
                tostring(expected),
                tostring(actual)
            ),
            2
        )
    end
end

local function test(name, run)
    if only and not name:find(only, 1, true) then
        return
    end
    local ok, errorMessage = xpcall(run, debug.traceback)
    if ok then
        passed = passed + 1
        print("PASS " .. name)
    else
        failed = failed + 1
        io.stderr:write("FAIL ", name, "\n", errorMessage, "\n")
    end
end

local function copy(value)
    if type(value) ~= "table" then
        return value
    end
    local result = {}
    for key, child in pairs(value) do
        result[key] = copy(child)
    end
    return result
end

local function runFile(name)
    local file = assert(loadfile("tests/" .. name .. ".lua"))
    if scenarios[name] then
        test(scenarios[name], function()
            file(addon, World, equal, test, copy, files)
        end)
    else
        file(addon, World, equal, test, copy, files)
    end
end

for index, name in ipairs(#wanted > 0 and wanted or suites) do
    if #wanted > 0 or index % parts == part % parts then
        runFile(name)
    end
end

print(("%d Lua passed, %d failed"):format(passed, failed))
if failed > 0 then
    os.exit(1)
end
