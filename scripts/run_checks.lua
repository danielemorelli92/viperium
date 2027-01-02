-- Runs one handoff fixture from checks/ under Lua 5.1.
-- The fixtures were written for texlua (Lua 5.3). This runner provides the few
-- 5.3 functions they use, then executes the fixture with its own arguments:
--   lua scripts/run_checks.lua checks/<fixture>.lua Viperium [mode...]
local fixture = assert(arg[1], "usage: run_checks.lua <fixture> <source> [mode...]")

table.unpack = table.unpack or unpack
if not bit32 then
    local ok, bitlib = pcall(require, "bit")
    if ok then
        bit32 = bitlib
    end
end
if _VERSION == "Lua 5.1" then
    local load51 = load
    -- Lua 5.3 load accepts a string chunk and an optional environment.
    load = function(chunk, name, _, env)
        local fn, message
        if type(chunk) == "string" then
            fn, message = loadstring(chunk, name)
        else
            fn, message = load51(chunk, name)
        end
        if fn and env then
            setfenv(fn, env)
        end
        return fn, message
    end
end

-- The fixtures load the few files they were written for. The pages now ask
-- GatheringAdvisor for zones: here it knows no places and answers with the
-- documented ones, as it does in the addon when nothing better is known.
local loadfile51 = loadfile
-- Files that were divided after the fixtures were written: a fixture names only
-- the old one and gets them all, in the order of Viperium.toc.
local divided = {
    Locale = {
        "Locale",
        "LocaleReleases",
        "LocaleNotices",
        "LocaleGear",
        "LocaleRoster",
        "LocaleWishes",
        "LocaleProfessions",
        "LocaleSpecializations",
        "LocaleCrafting",
        "LocaleDungeons",
        "LocaleGroups",
        "LocaleCompetitions",
        "LocaleCalendar",
        "LocaleGuild",
        "LocaleGuides",
        "LocaleDiagnostics",
        "Terms",
    },
    Main = { "Wishes", "MainEvents", "Main" },
    Private = { "Private", "PrivateInventory", "PrivateProfessions" },
    MemberProfiles = { "MemberProfiles", "MemberProfilesOwn" },
    Store = { "Store", "StoreDeparture" },
    Theme = { "Theme", "ThemeControls", "ThemeParts", "ThemeSkins", "ThemeTooltip" },
    UI = {
        "UI",
        "UIWindow",
        "UIPages",
        "UINavigation",
        "UIMinimap",
        "UIGuidami",
        "UINotices",
        "DiagnosticsReport",
    },
    RewardRecipeMaterialsView = {
        "ProfessionBoard",
        "RewardRecipeMaterialsView",
        "ProfessionLayout",
        "ProfessionBanner",
        "ProfessionCards",
        "ProfessionSources",
        "ProfessionFacts",
        "ProfessionSteps",
        "GuidedBatch",
        "GuidedBatchPanel",
        "GuidedBatchAction",
        "GuidedBatchPage",
        "GuidedBatchState",
        "ProfessionPathFood",
        "ProfessionPathRoute",
        "ProfessionPath",
        "Pointer",
        "ProfessionStations",
        "GuidamiPathStops",
        "GuidamiPathState",
        "GuidamiPath",
        "GuidamiSpecialization",
        "ProfessionPages",
    },
    Calendar = { "Calendar", "CalendarEdits", "CalendarArrivals", "CalendarSignups", "CalendarNotices" },
    CalendarView = {
        "CalendarView",
        "CalendarBoardView",
        "CalendarAgendaView",
        "CalendarDayView",
        "CalendarDetailView",
        "CalendarReadyView",
        "CalendarComingView",
        "CalendarLineupView",
    },
    CompetitionView = {
        "CompetitionView",
        "CompetitionBoardView",
        "CompetitionDetailView",
        "CompetitionStandingsView",
        "CompetitionOrganizerView",
        "CompetitionHistoryView",
        "CompetitionFormView",
        "CompetitionPointsView",
    },
    Competitions = {
        "Competitions",
        "CompetitionEdits",
        "CompetitionPlayers",
        "CompetitionPackets",
        "CompetitionResults",
        "CompetitionCatches",
        "CompetitionBattlegrounds",
        "CompetitionPoints",
        "CompetitionOutcome",
        "CompetitionArchive",
        "CompetitionRecovery",
    },
    Tournaments = { "Tournaments", "TournamentEdits", "TournamentPackets", "TournamentRecovery" },
    Dashboard = { "Dashboard", "DashboardWaiting" },
    Guides = { "Guides", "GuidesReaders", "GuidesChoice" },
    RewardExperienceView = { "RewardExperienceView", "RewardExperienceRows", "RewardExperienceQuest" },
    RewardRecipeMaterials = {
        "RewardRecipeMaterials",
        "RewardRecipeMaterialsProgress",
        "RewardRecipeMaterialsPoints",
        "RewardRecipeMaterialsPlaces",
    },
    FarmLeatherworkingSlice = {
        "FarmLeatherworkingSlice",
        "FarmLeatherworkingZones",
        "FarmLeatherworkingBatch",
        "FarmLeatherworkingLater",
    },
    ProfessionChoice = { "ProfessionChoice", "ProfessionChoiceCompare", "ProfessionChoiceAdvice" },
    AuctionPrices = { "AuctionPrices", "AuctionPricesPlan", "AuctionPricesChoice", "AuctionPricesHouse" },
    GuidamiFrame = { "GuidamiFrame", "GuidamiFrameContent" },
    Activities = { "Activities", "ActivitiesScan" },
    ReleaseView = { "Wishes", "ReleaseNews", "ShortcutControl", "ReleaseView" },
    Upgrade = {
        "Upgrade",
        "UpgradeWeights",
        "UpgradeSlots",
        "UpgradeCaps",
        "UpgradeContext",
        "UpgradeScore",
        "UpgradeSets",
        "UpgradeEvidence",
        "UpgradeRecipients",
    },
    Upgrades = { "Upgrades", "UpgradesItems", "UpgradesLoadout", "UpgradesOffers", "UpgradesRecipients" },
}
-- The facts are in ViperiumDB: a file of Viperium finds those the fixture did
-- not write itself.
local database
local function withDatabase(chunk, path)
    return function(name, addon)
        if not database then
            loadfile51("tests/database.lua")()()
            database, ViperiumData = ViperiumData, nil
        end
        for key, value in pairs(database) do
            if rawget(addon, key) == nil then
                rawset(addon, key, value)
            end
        end
        -- The zone pictures of Art and FarmZoneMap.
        if not rawget(addon, "MapArt") then
            assert(loadfile51("Viperium/MapArt.lua"))(name, addon)
        end
        -- What every file that opens a window of the client asks.
        if not rawget(addon, "GameWindows") then
            assert(loadfile51("Viperium/GameWindows.lua"))(name, addon)
        end
        -- Who sells only during a feast, for the prices and the professions.
        if
            not rawget(addon, "WorldEvents")
            and (path:find("AuctionPrices.lua", 1, true) or path:find("ProfessionFacts.lua", 1, true))
        then
            if not rawget(addon, "CalendarDate") then
                assert(loadfile51("Viperium/CalendarDate.lua"))(name, addon)
            end
            assert(loadfile51("Viperium/WorldEvents.lua"))(name, addon)
        end
        -- Opzioni asks it about its row and Main tells it the time; the
        -- fixtures have no joystick.
        if
            not rawget(addon, "GamepadWheel")
            and (path:find("ReleaseView.lua", 1, true) or path:find("Main.lua", 1, true))
        then
            addon.GamepadWheel = { about = function() end, tick = function() end }
        end
        chunk(name, addon)
    end
end
local function loadSingle(path, ...)
    local chunk, message = loadfile51(path, ...)
    if not chunk then
        chunk = loadfile51((path:gsub("^Viperium/", "ViperiumDB/")))
    end
    if chunk and path:find("Viperium/", 1, true) == 1 then
        chunk = withDatabase(chunk, path)
    end
    -- The fixtures expect the Italian names, as with QuestIT active.
    if chunk and path:find("Viperium/Terms.lua", 1, true) then
        return function(name, addon)
            QuestIT = assert(loadfile51("tests/questit.lua"))()()
            chunk(name, addon)
            QuestIT = nil
        end
    end
    -- The long readings pause between frames: nothing pauses in a fixture.
    if chunk and (path:find("RecipeReader.lua", 1, true) or path:find("Main.lua", 1, true)) then
        return function(name, addon)
            if not addon.Slices then
                assert(loadfile51((path:gsub("[%w_]+%.lua$", "Slices.lua"))))(name, addon)
            end
            chunk(name, addon)
        end
    end
    -- A fixture builds its own window, without the notices of the real one.
    if chunk and path:find("Viperium/UI.lua", 1, true) then
        return function(name, addon)
            chunk(name, addon)
            addon.UI.toasts = {}
            -- "Indietro" of the bar (ShellBack.lua) is not part of these fixtures.
            addon.UI.leaving = addon.UI.leaving or function() end
            addon.UI.walked = addon.UI.walked or function() end
        end
    end
    if not chunk or not path:find("RewardRecipeMaterialsView.lua", 1, true) then
        return chunk, message
    end
    return function(name, addon)
        addon.GatheringAdvisor = addon.GatheringAdvisor
            or {
                skills = {},
                source = function() end,
                available = function()
                    return false
                end,
                material = function(_, _, place)
                    return place
                end,
                zone = function(_, skill, rank)
                    local map = addon.ProfessionAdvice.gatheringZone(skill, rank)
                    if map and addon.GatheringPlaces then
                        return map, addon.GatheringPlaces.leveling(skill, rank)
                    end
                    return map
                end,
            }
        addon.ProfileReader = addon.ProfileReader or { professions = function() end }
        -- The professions to learn have their own tests: nothing is missing here.
        addon.ProfessionLearning = addon.ProfessionLearning
            or {
                missing = function() end,
                new = function()
                    return {
                        frame = {
                            IsShown = function()
                                return false
                            end,
                        },
                        show = function()
                            return false
                        end,
                    }
                end,
            }
        -- Which guides are followed is tested in tests/guides.lua.
        addon.Guides = addon.Guides
            or {
                id = function(kind, key)
                    return kind .. ":" .. tostring(key)
                end,
            }
        addon.FollowButton = addon.FollowButton
            or {
                new = function(parent)
                    return addon.Theme.button(parent, "", 104, 34, function() end)
                end,
                set = function() end,
            }
        if type(rawget(addon.Theme, "textWidth")) ~= "function" then
            addon.Theme.textWidth = function(region)
                local text = type(region) == "table" and region.text
                return type(text) == "string" and #text * 7 or 0
            end
        end
        -- The choice between the two chapters has no height here.
        if type(rawget(addon.Theme, "layoutChoices")) ~= "function" then
            addon.Theme.layoutChoices = function()
                return 0
            end
        end
        if not addon.Facts then
            assert(loadfile51((path:gsub("RewardRecipeMaterialsView", "Facts"))))(name, addon)
        end
        -- Where the creature of a pattern stands: the fixtures do not ask.
        addon.ItemSources = addon.ItemSources or { area = function() end }
        -- No specialization to show nor to follow.
        addon.Specializations = addon.Specializations
            or { any = function() end, task = function() end, professions = function() end }
        addon.SpecializationNotice = addon.SpecializationNotice
            or { fresh = function() end, opened = function() end, blink = function() end }
        chunk(name, addon)
        -- The addon always has its prices, and plans what is missing with them. A
        -- fixture that looks at that plan asks for them; none was ever read.
        function usePrices(core)
            for _, part in ipairs({ "Slices", "AuctionPrices" }) do
                if not addon[part] then
                    assert(loadfile((path:gsub("RewardRecipeMaterialsView", part))))(name, addon)
                end
            end
            core.platform.serverTime = core.platform.serverTime
                or function()
                    return 100
                end
            core.private.rankCost = core.private.rankCost or function() end
            core.prices = addon.AuctionPrices.new(core)
        end
    end
end

function loadfile(path, ...)
    local folder, name = path:match("^(Viperium/)([%w_]+)%.lua$")
    if not divided[name] then
        return loadSingle(path, ...)
    end
    return function(...)
        for _, part in ipairs(divided[name]) do
            assert(loadSingle(folder .. part .. ".lua"))(...)
        end
    end
end

-- The rows of a block of facts as one text: "Name: value · detail" lines.
function factsText(block)
    local lines = {}
    for _, entry in ipairs(block.list) do
        if type(entry) == "string" then
            lines[#lines + 1] = entry
        elseif entry.title then
            lines[#lines + 1] = entry.title .. (entry.hint and " · " .. entry.hint or "")
        else
            lines[#lines + 1] = entry[1]
                .. ": "
                .. entry[2]
                .. (entry.detail and " · " .. entry.detail or "")
        end
    end
    return table.concat(lines, "\n")
end

-- Everything the card of the current step says: title, remark and facts.
function stepText(view)
    local step = view.step
    return table.concat({ step.label.text or "", step.remark.text or "", factsText(step.facts) }, "\n")
end

-- The whole path: the current step, the later cards with the lines that a click
-- opens, and what each panel says it is for.
function pathText(view)
    local board, texts = view.board, { stepText(view) }
    local function lines(card)
        for index, line in ipairs(card.lines) do
            if index <= card.filled then
                texts[#texts + 1] = (line.name.text or "") .. " " .. (line.count.text or "")
            end
        end
    end
    lines(view.step)
    for _, card in ipairs(board.steps) do
        if card.shown then
            texts[#texts + 1] = card.title.text or ""
            lines(card)
        end
    end
    texts[#texts + 1] = board.pathBox.title.text or ""
    if view.reagentRows[1] and view.reagentRows[1].shown then
        texts[#texts + 1] = board.materialsBox.meta.text or ""
    end
    return table.concat(texts, "\n")
end

-- Asserts what a row of "Materiali" says: bags out of total, or the total alone
-- when the bags were not read (`have` nil or false).
function checkMaterial(view, index, total, have)
    local row = view.reagentRows[index]
    local expected = have and ("%d/%d"):format(math.min(have, total), total) or ("× %d"):format(total)
    local text = row.count.text or ""
    assert(
        row.shown and (text == expected or text:find(expected .. " · ", 1, true) == 1),
        index .. ": " .. text
    )
end

-- A page that names something to craft shows it as the current or a later step.
function craftShown(view)
    return pathText(view):find("Crea ", 1, true) ~= nil or pathText(view):find("Impara ", 1, true) ~= nil
end

local forwarded = { [0] = fixture }
for index = 2, #arg do
    forwarded[index - 1] = arg[index]
end
arg = forwarded
local chunk = assert(loadfile(fixture))
chunk(unpack(forwarded))
