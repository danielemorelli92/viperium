local _, addon = ...
local Cases, Rehearsal, Theme = addon.RehearsalCases, addon.Rehearsal, addon.Theme
local add, clock, me, profiles = Cases.add, Cases.clock, Cases.me, Cases.profiles

-- Rehearsals of one character: what waits on Panoramica, the pieces to put on,
-- gathering, the first professions and dungeons, Collezione and Reputazioni.

-- The gear of an invented warrior, who wears the best pieces but here: { slot,
-- the better piece, the worn one, points, percentage, what changes }.
local build = "warriorFury"
local inBags = {
    { "BackSlot", 13340, nil, 14.2, 3.1, { agility = 15, attackPower = 20, armor = 45 } },
    { "HandsSlot", 15063, 11730, 9.6, 2.1, { attackPower = 28, stamina = 9, armor = -190 } },
    { "Finger1Slot", 13098, nil, 8.4, 1.8, { attackPower = 16, stamina = 7 } },
}
local toGet = {
    { "HeadSlot", 12587, 11729, 13.1, 2.9, { strength = 13, stamina = 7, armor = -120 } },
    { "ShoulderSlot", 12927, nil, 11.7, 2.6, { attackPower = 24, armor = 129 } },
}
-- One of them is in the bank.
local banked = 12927
-- The game says nothing and does not put it on.
local refused = 13098

local function comparison(core, row)
    local slot, id, worn, gain, share, stats = unpack(row, 1, 6)
    local function piece(item)
        local name = addon.NameCatalog.itemName(core.platform, item) or addon.L.pickerUnknownItem
        return { id = item, link = "item:" .. item, name = name }
    end
    local changes, base = {}, worn and gain or 0
    for stat, delta in pairs(stats) do
        changes[stat] = { delta = delta, points = 0 }
    end
    return {
        contractVersion = 1,
        comparisonMetric = "score",
        item = piece(id),
        slot = slot,
        baseline = base,
        value = base + gain,
        deltaRaw = gain,
        gainPercent = share,
        replacementSlots = { slot },
        equipped = { [slot] = worn and piece(worn) or false },
        changes = changes,
    }
end

-- What it wears, and what is still in its bags.
local function inventGear(stage)
    local gear = { worn = {}, bags = {} }
    for _, slot in ipairs(addon.EquipmentChoices.slots) do
        local id = addon.PreRaid.piece(build, slot)
        gear.worn[slot] = id and { id = id, link = "item:" .. id }
    end
    for _, list in ipairs({ inBags, toGet }) do
        for _, row in ipairs(list) do
            gear.worn[row[1]] = row[3] and { id = row[3], link = "item:" .. row[3] } or nil
        end
    end
    for index, row in ipairs(inBags) do
        gear.bags[index] = row
    end
    stage.invented.gear = gear
    return gear
end

-- A moment after «Indossa» the piece is on, as in the game.
local function pretend(stage, choice)
    if choice.id == refused then
        return true
    end
    local gear = stage.invented.gear
    stage:after(stage.core.platform:time() - stage.startedAt + 1, function()
        for index, row in ipairs(gear.bags) do
            if row[2] == choice.id then
                table.remove(gear.bags, index)
                gear.worn[row[1]] = { id = choice.id, link = choice.link }
                break
            end
        end
    end)
    return true
end

--- Equipaggiamento without its lists and its scan, which are of the real pieces:
--- the first look alone, on the invented ones.
function Cases.equipment(stage)
    local core, window = stage.core, stage.window
    local pane = CreateFrame("Frame", nil, window)
    pane:SetPoint("TOPLEFT", window.anchor, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local board = addon.EquipmentBoard.new(core, pane, {
        guide = Rehearsal.unavailable,
        dungeon = Rehearsal.unavailable,
        lists = Rehearsal.unavailable,
        action = function() end,
        current = function()
            return true
        end,
        wear = function(choice)
            return pretend(stage, choice)
        end,
    })
    local view, shown = { pane = pane, board = board }, nil
    function view.refresh()
        local piece = stage.invented.piece
        board.frame:SetShown(piece == nil)
        if piece then
            view.guide = view.guide or addon.ItemGuideView.new(core, pane, { quest = Rehearsal.unavailable })
            return view.guide:open(piece, nil, core.platform:time() or 0)
        elseif view.guide then
            view.guide:close()
        end
        local gear = stage.invented.gear or inventGear(stage)
        if shown ~= gear then
            shown, board.slot, board.asked = gear, nil, nil
        end
        local rows, wear = {}, {}
        for index, row in ipairs(toGet) do
            local sources = {}
            if row[2] == banked then
                sources[1] = { kind = "bank", data = { kind = "bank" } }
            end
            for at, source in ipairs(row[2] ~= banked and addon.ItemSteps.sources(core, row[2]) or {}) do
                sources[at] = { kind = source.kind, data = source }
            end
            rows[index] = { comparisonResult = comparison(core, row), pilotSources = sources }
        end
        for index, row in ipairs(gear.bags) do
            local result = comparison(core, row)
            wear[index] = { slot = row[1], item = result.item, result = result }
        end
        local pieces = addon.PreRaid.pieces(build)
        local model = addon.EquipmentChoices.build(core, rows, gear.worn, {}, pieces, nil, wear)
        board:draw(model, false, core.platform:time() or 0)
    end
    return view
end

add("scenes", "gearAtHand", function(stage)
    stage:openPage("upgrades")
end)

-- What the panel beside the character window reads, from the invented gear.
local function besideState(stage, gear)
    local core, total = stage.core, #addon.EquipmentChoices.slots
    local state =
        { percent = 88, name = addon.PreRaid.buildName(build), total = total, done = total - #toGet }
    state.wear, state.next, state.slots = {}, {}, {}
    local ready, better = {}, {}
    for index, row in ipairs(gear.bags) do
        state.wear[index] = { slot = row[1], id = row[2], held = "bags", percent = row[5] }
        ready[row[1]] = "bags"
    end
    for index, row in ipairs(toGet) do
        local detail = addon.L.equipmentSlots[row[1]]
        local place = addon.GearBeside.place(core, row[2])
        state.next[index] = { slot = row[1], id = row[2], detail = detail, place = place, percent = row[5] }
        better[row[1]] = true
    end
    for index, slot in ipairs(addon.EquipmentChoices.slots) do
        local worn = gear.worn[slot]
        state.slots[index] = {
            slot = slot,
            id = worn and worn.id,
            link = worn and worn.link,
            tone = better[slot] and "better" or "best",
            ready = ready[slot],
        }
    end
    return state
end

-- The panel beside the character window, alone here: «Indossa» pretends.
add("notices", "gearBeside", function(stage)
    local gear = inventGear(stage)
    local view = addon.GearBesideView.new(stage.core, {
        page = Rehearsal.unavailable,
        piece = Rehearsal.unavailable,
        wear = function(row)
            pretend(stage, { id = row.id, link = "item:" .. row.id })
        end,
        canWear = function()
            return true
        end,
    })
    view.model = {
        stamp = function()
            return { #gear.bags }
        end,
        read = function()
            return besideState(stage, gear)
        end,
    }
    function view.theirs()
        return false
    end
    function view.shut()
        view.panel:Hide()
    end
    stage.ui.gearBeside = view
    view:present()
    stage:after(25, function()
        view.panel:Hide()
    end)
end)

-- Two rolls with the line under them: a piece for the player, one that a member of
-- the guild needs more. The window of the game is an empty box with the piece.
add("notices", "rollHint", function(stage)
    local texts = addon.L.rollHint
    local panel = CreateFrame("Frame", nil, UIParent)
    panel:SetSize(277, 220)
    panel:SetPoint("CENTER", 0, 120)
    local rolls = {
        { 13340, { you = texts.you:format("+3,1%"), tone = "gain", bis = true, group = texts.nobody } },
        {
            13098,
            {
                you = texts.less,
                tone = "less",
                group = texts.other:format(addon.Widgets.memberName(stage.core.roster.namedMembers[2])),
                gain = "+5,4%",
            },
        },
    }
    for index, roll in ipairs(rolls) do
        local window = CreateFrame("Frame", nil, panel)
        window:SetSize(277, 67)
        window:SetPoint("TOP", 0, -(index - 1) * 110)
        Theme.roundBox(window, Theme.colors.content, Theme.colors.dividerStrong)
        local slot = Theme.itemSlot(window, 40)
        slot:SetPoint("LEFT", 12, 0)
        local color = Theme.setItemSlot(slot, roll[1])
        local name = Theme.textLine(window, "body", color)
        name:SetPoint("LEFT", 62, 0)
        name:SetPoint("RIGHT", -10, 0)
        name:SetText(addon.Widgets.display(addon.NameCatalog.itemName(stage.core.platform, roll[1]) or ""))
        local box = addon.RollHint.box(panel)
        box:SetPoint("TOP", window, "BOTTOM", 0, 2)
        addon.RollHint.fill(box, roll[2], 261)
    end
    stage.ui.rollHint = { panel = panel }
    stage:after(20, function()
        panel:Hide()
    end)
end)

-- The guide of Thrall's Resolve: two quests behind, one in progress inside a
-- dungeon, one that comes later.
add("scenes", "questPiece", function(stage)
    local api = stage.core.platform.api
    local function behind(id)
        return id >= 3900 and id <= 4002
    end
    stage:replace(
        api,
        "C_QuestLog",
        setmetatable({
            IsQuestFlaggedCompleted = behind,
            IsOnQuest = function(id)
                return id == 4003
            end,
            ReadyForTurnIn = function() end,
            IsComplete = function() end,
            GetQuestObjectives = function()
                return { { type = "event", text = "Princess Moira Bronzebeard: 0/1", finished = false } }
            end,
        }, { __index = api.C_QuestLog })
    )
    stage:replace(addon.ItemSteps, "owned", function() end)
    stage.invented.piece = 12544
    stage:openPage("upgrades")
end)

-- All that Panoramica may have on top: a raid to answer, better pieces in the
-- bags and a new version.
add("scenes", "homeWaiting", function(stage)
    local core, swaps = stage.core, {}
    Cases.openRaid(stage, 1)
    for _, row in ipairs(inBags) do
        swaps[row[1]] = { id = row[2], identity = "item:" .. row[2], held = "bags" }
    end
    stage:replace(
        core,
        "upgrades",
        setmetatable({
            core = core,
            personalRevision = 0,
            ownedSets = { active = { owner = me(stage), personalRevision = 0, swaps = swaps } },
            loadoutOwned = function() end,
            -- The reputations ask for the builds, which would write the real set.
            loadoutBoth = function() end,
        }, { __index = stage.real.upgrades })
    )
    local release = stage.real.release
    stage:replace(
        core,
        "release",
        setmetatable({
            latest = { code = release.current.code + 1, text = "99.0.0" },
        }, { __index = release })
    )
    stage:openPage("overview")
end)

-- Panoramica of who took every guide away, in a guild where nothing goes on.
add("scenes", "homeEmpty", function(stage)
    local core = stage.core
    core.settings.followed = { [core.character] = {} }
    core.settings.firstSteps = { [core.character] = "over" }
    stage:openPage("overview")
end)

-- Panoramica of who has just installed the addon, at level 24.
add("scenes", "homeFirst", function(stage)
    local core, level = stage.core, 24
    core.settings.followed = { [core.character] = {} }
    core.settings.firstSteps = {}
    stage:replace(core.groups, "level", function()
        return level
    end)
    local skills = { { id = 165, name = addon.L.rehearsalTexts.leather, rank = 90, maximum = 150 } }
    core.profiles = setmetatable({
        localProfile = function()
            return { professions = { values = skills } }
        end,
    }, { __index = stage.real.profiles })
    stage:replace(
        core,
        "discord",
        setmetatable({
            link = function()
                return addon.GuildLinks.url("D", "esempio")
            end,
            ownName = function()
                return ""
            end,
        }, { __index = core.discord })
    )
    local map = 1442
    local name = addon.NameCatalog.zoneName(core.platform, map) or "Stonetalon Mountains"
    stage:setActivities({
        quests = {},
        dungeons = {},
        zones = { { kind = "zone", id = map, map = map, name = name, low = 15, high = 27, potential = 15 } },
    })
    -- The zone of the sample character, not the rounds of who plays.
    stage:replace(core.tours, "zones", function() end)
    function core.activities.professionCaptures()
        return {}
    end
    stage:openPage("overview")
end)

-- Herbalism at the character's level, with a few places the guild found.
add("notices", "gathering", function(stage)
    local core = stage.core
    local rank = math.max(1, math.min(290, (core.groups:level() or 60) * 5))
    local profile = { professions = { values = { { id = 182, rank = rank, maximum = 300 } } } }
    core.profiles = {
        localProfile = function()
            return profile
        end,
    }
    local spots = {}
    for index = 1, 12 do
        spots[index] = { item = 2447, x = 0.35 + index % 4 * 0.03, y = 0.4 + index % 3 * 0.04, skin = false }
    end
    core.fieldData = {
        revision = "rehearsal",
        spots = function()
            return spots
        end,
    }
    stage.ui:openGathering({ skill = 182 })
end)

-- One reward per state, with the first catalogue entry of each kind.
add("scenes", "collection", function(stage)
    local rows, entries = {}, {}
    for _, entry in ipairs(addon.SpecialQuestData) do
        entries[entry.key] = entry
    end
    local function reward(key, state, step, fields)
        local entry = entries[key]
        local quest = entry.steps[step] or {}
        local row = {
            kind = "quest",
            id = quest[1],
            name = quest[2] and addon.GameNames.quest(quest[1], quest[2]),
            map = quest[3],
            x = quest[4],
            y = quest[5],
            npc = quest[6],
            state = state,
            step = step,
            special = entry,
            invented = true,
        }
        for name, value in pairs(fields or {}) do
            row[name] = value
        end
        rows[#rows + 1] = row
    end
    reward("cortelloBag", "now", 2, { worn = 6, suited = true })
    -- One to hand in far from where it was taken, one still in progress.
    local finish = addon.QuestPlaces.finish(79007)
    reward("sleepingBag", "now", 1, {
        active = true,
        ready = true,
        suited = true,
        map = finish.map,
        x = finish.x,
        y = finish.y,
    })
    reward("stopwatch", "now", 1, { active = true, suited = true })
    local progress = rows[#rows]
    local work = addon.QuestPlaces.work(progress.id) or {}
    progress.map, progress.x, progress.y, progress.npc = work.map, work.x, work.y, nil
    reward("torch", "now", 1)
    -- The quests are over, the pieces are still to be joined.
    reward("disguise", "now", 4, { held = 1, suited = true })
    reward("talisman", "later", 1)
    reward("symbols", "later", 1)
    reward("compass", "done", 5)
    reward("library", "done", 4)
    stage:setActivities({ collection = rows })
    stage:openPage("collection")
end)

-- A character that has just started: no profession, no dungeon to suggest.
local function newcomer(stage)
    local core, level = stage.core, 5
    stage:replace(core.platform.api, "UnitLevel", function()
        return level
    end)
    core.roster.members[me(stage)].level = level
    profiles(stage, function()
        return { professions = { values = {}, observedAt = clock(stage) } }
    end)
    stage:setActivities({ dungeons = {}, hasDungeons = true })
end

add("scenes", "firstProfession", function(stage)
    newcomer(stage)
    stage:openPage("rewardRecipeMaterials")
end)

-- A blacksmith on the way to Weaponsmith: the quest is taken, half of what it
-- asks for is in the bags. The page asks which one to follow first.
add("scenes", "specialization", function(stage)
    local core, api = stage.core, stage.core.platform.api
    stage:replace(core.roster.members[me(stage)], "level", 46)
    profiles(stage, function()
        return {
            professions = {
                values = {
                    { slot = 1, id = 164, name = addon.L.professionNames[164], rank = 232, maximum = 300 },
                    { slot = 2, id = 186, name = addon.L.professionNames[186], rank = 240, maximum = 300 },
                },
                observedAt = clock(stage),
            },
        }
    end)
    stage:replace(api, "C_QuestLog", {
        IsQuestFlaggedCompleted = function()
            return false
        end,
        IsOnQuest = function(id)
            return id == 5302
        end,
    })
    stage:replace(api, "C_SpellBook", {
        IsSpellKnown = function()
            return false
        end,
    })
    stage:replace(addon.PieceCosts, "held", function(_, id)
        return ({ [3853] = 4, [3855] = 1 })[id] or 0
    end)
    core.settings.specializations = nil
    stage:openPage("rewardRecipeMaterials")
    stage.window.views.rewardRecipeMaterials:showSkill(164, true)
end)

add("scenes", "firstDungeon", function(stage)
    newcomer(stage)
    stage:openPage("activities")
end)

-- The panel that covers Reputazioni until everything on it has arrived.
add("scenes", "reputationsLoading", function(stage)
    stage:openPage("reputations")
    stage.window.views.reputations:reload(4)
end)

-- "Lo voglio": some pieces of the dungeons in the list, the first ones followed,
-- and two guild members who look for the same ones.
local wished =
    { 11815, 11726, 12927, 13164, 12587, 13965, 15063, 12640, 19325, 13340, 13098, 871, 11784, 22340 }
local function wishes(stage, count, followed)
    local core, at, items = stage.core, clock(stage), {}
    for index = 1, count do
        items[wished[index]] = { at = at - index * 60, followed = index <= followed and index or nil }
    end
    core.settings.wishes = { [me(stage)] = { items = items, changed = at } }
    core.guild.wishes = {}
    for index = 1, 2 do
        core.guild.wishes[stage.guests[index]] = { at = at, heard = at, ids = { 11815, 13164, 13965 } }
    end
    return core.wishes
end

if addon.Wishes.enabled then
    add("notices", "wishSaved", function(stage)
        local list = wishes(stage, 3, 0)
        local id = 13098
        -- The character may have the real one: what is saved here is invented.
        stage:replace(addon.ItemSteps, "owned", function() end)
        list:remove(id)
        stage.ui:wishes():want(id)
    end)

    add("notices", "wishFull", function(stage)
        wishes(stage, 13, 12)
        stage.ui:wishes():follow(wished[13])
    end)

    add("scenes", "wishList", function(stage)
        wishes(stage, #wished, 9)
        stage:openPage("bisRoad", "wishes")
    end)
end

-- A warrior of level 56 with nothing of the list: some dungeons can be finished
-- now, the others wait for a level.
local function climbing(stage)
    local core = stage.core
    local squads = addon.Squads.of(core)
    core.settings.wishMode = "pre"
    stage:replace(core.roster.members[me(stage)], "level", 56)
    stage:replace(addon.ItemSteps, "owned", function() end)
    stage:replace(squads, "advance", function()
        return false
    end)
    squads.fits[me(stage)] = { state = "level", at = math.huge, build = "warriorFury" }
end

add("scenes", "wishRoad", function(stage)
    climbing(stage)
    stage:openPage("bisRoad", "todo")
end)

add("scenes", "wishDetail", function(stage)
    climbing(stage)
    stage:openPage("bisRoad", "detail")
end)
