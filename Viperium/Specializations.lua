local _, addon = ...
-- The specializations of the professions: which one suits the character, how far
-- each is and what to do next, step by step. What the character has done
-- already counts: quests handed in or in the journal, things in the bags or in
-- the bank, recipes learned. The facts are in SpecializationData; the page that
-- shows them is ProfessionSpecializationView.
local Specializations = {}
addon.Specializations = Specializations

local Data = addon.SpecializationData
local display = addon.Widgets.display
-- The quests behind that are named one by one, and those ahead.
local shownQuests = 3

local function member(core)
    local members = core.roster and core.roster.members
    return members and members[core.character] or nil
end

local function finished(core, id)
    return addon.PieceCosts.finished(core, id)
end

--- Whether the character has a specialization: what the client says now, else
--- what was last read.
local function known(core, spell)
    local platform = core.platform
    local api = platform.api
    local bank = api.Enum and api.Enum.SpellBookSpellBank
    local live = spell
        and api.C_SpellBook
        and bank
        and platform:read(api.C_SpellBook.IsSpellKnown, spell, bank.Player)
    if type(live) == "boolean" then
        return live
    end
    local profile = core.profiles and core.profiles:localProfile(core.character)
    local specs = profile and profile.combat and profile.combat.professionSpecs
    return specs ~= nil and specs[spell] == true
end

--- How the character is played: "TANK", "HEALER", "caster" or "physical".
function Specializations.play(core)
    local own = member(core)
    local profile = own and core.profiles and core.profiles:localProfile(core.character)
    local scoring = profile and core.profiles:scoringProfile(core.character, profile)
    local build = scoring and addon.Upgrade.resolveBuild(own, scoring)
    if not build then
        return nil
    end
    if build.role == "TANK" or build.role == "HEALER" then
        return build.role
    end
    return build.spec and build.spec.mode
        or build.model and "physical"
        or addon.Upgrade.damageKinds[own.classID]
end

-- The version of a quest to talk about: the one done, the one in the journal,
-- else the first.
local function version(core, quest)
    for _, id in ipairs(quest.ids) do
        if finished(core, id) then
            return id, true
        end
    end
    for _, id in ipairs(quest.ids) do
        if addon.Navigation.questStage(core.platform, id) then
            return id, false
        end
    end
    return quest.ids[1], false
end

-- Whether another path of the same choice is known to the client.
local function otherKnown(core, key, path)
    for _, other in ipairs(Data.order[path.profession]) do
        local row = Data.paths[other]
        if other ~= key and not row.special and row.parent == path.parent and known(core, row.spell) then
            return true
        end
    end
    return false
end

--- Whether the character has a path. Its last quest counts too, unless the
--- profession has been learned anew since: its rank is then below what the path
--- asks for, or another path has taken the place of this one.
function Specializations.has(core, key)
    local path = Data.paths[key]
    local _, over = version(core, path[#path])
    if path.special then
        return over
    elseif known(core, path.spell) then
        return true
    end
    local skill = over and addon.WorldGear.profession(core, path.profession)
    return skill ~= nil
        and skill ~= false
        and (skill.rank or 0) >= path.rank
        and not otherKnown(core, key, path)
end
local has = Specializations.has

-- Settings ------------------------------------------------------------------

-- { guides = { [profession] = the path chosen }, from = { [profession] = the one
-- learned when it was chosen }, buy = true } of this character.
local function choices(core, create)
    local settings = core.settings
    if type(settings) ~= "table" or not core.character then
        return {}
    end
    if type(settings.specializations) ~= "table" then
        if not create then
            return {}
        end
        settings.specializations = {}
    end
    local own = settings.specializations[core.character]
    if type(own) ~= "table" then
        own = {}
        if create then
            settings.specializations[core.character] = own
        end
    end
    return own
end
Specializations.choices = choices

--- Whether the character makes what the quests ask for, or has it made.
function Specializations.makes(core)
    return choices(core).buy ~= true
end

function Specializations.setMakes(core, makes)
    choices(core, true).buy = not makes and true or nil
end

-- Who it suits ----------------------------------------------------------------

--- The guild members with a specialization, by name.
function Specializations.holders(core, spell)
    local names = {}
    for _, row in ipairs(core.roster and core.roster.namedMembers or {}) do
        local profile = row.guid ~= core.character and core.profiles:memberProfile(row.guid)
        local specs = profile and profile.combat and profile.combat.professionSpecs
        if specs and specs[spell] then
            names[#names + 1] = addon.Widgets.memberName(row)
        end
    end
    table.sort(names)
    return names
end

local function contains(list, value)
    for _, entry in ipairs(list or {}) do
        if entry == value then
            return true
        end
    end
    return false
end

-- The mastery for the weapon in the hand, else for the class.
local function master(core, own)
    local profile = core.profiles:localProfile(core.character)
    local worn = profile and profile.equipment and profile.equipment.MainHandSlot
    local facts = worn and worn.id and addon.DungeonCatalogue.itemFacts(core.platform, worn.id)
    for key, kinds in pairs(facts and facts.class == 2 and Data.masters or {}) do
        if kinds[facts.subclass] then
            return key, "weapon"
        end
    end
    local key = own and Data.masterOfClass[own.classID]
    return key, key and "weaponClass"
end

--- The path of a profession to advise, and why (a key of
--- L.specialization.reasons). Nil where there is nothing to choose.
function Specializations.advised(core, profession)
    local order, rules = Data.order[profession], Data.advice[profession]
    if not order or not rules then
        return nil
    end
    local own = member(core)
    if profession == 164 and has(core, "weaponsmith") then
        return master(core, own)
    end
    local play = Specializations.play(core)
    for _, rule in ipairs(own and rules or {}) do
        if
            (not rule.classes or contains(rule.classes, own.classID)) and (not rule.play or rule.play == play)
        then
            if not rule.path then
                break
            end
            return rule.path, rule.reason
        end
    end
    local best, least
    for _, key in ipairs(Data.fallback[profession] or {}) do
        local count = #Specializations.holders(core, Data.paths[key].spell)
        if not least or count < least then
            best, least = key, count
        end
    end
    return best, "guild"
end

-- The steps -------------------------------------------------------------------

local function add(list, title, meta, done, ...)
    local step = { title = title, meta = meta ~= "" and meta or nil, state = done and "done" or "todo" }
    step.actions = { ... }
    list[#list + 1] = step
    return step
end

local function itemName(core, id, name)
    return display(addon.NameCatalog.itemName(core.platform, id) or addon.GameNames.item(name))
end

local function professionName(id)
    return addon.L.professionNames[id]
end

-- Nil while the recipes of the profession were never read.
local function learned(core, profession, craft)
    if core.recipes then
        return core.recipes:learning({ spell = craft.spell, profession = profession })
    end
end

-- Whether a pattern is in the bags, where it can be used.
local function inBags(core, id)
    local api = core.platform.api
    local count = api.C_Item and api.C_Item.GetItemCount or api.GetItemCount
    local held = count and core.platform:read(count, id, false)
    return addon.isInteger(held, 1, 10000000)
end

-- What is still to gather for `count` more pieces.
local function materials(core, craft, count)
    local texts = {}
    for id, each in craft.materials:gmatch("(%d+)x(%d+)") do
        id = tonumber(id)
        texts[#texts + 1] = ("%d %s"):format(each * count, itemName(core, id, Data.materials[id]))
    end
    return addon.L.specialization.materials:format(table.concat(texts, ", "))
end

-- Where a pattern comes from, how to get there, and the source itself.
local function patternSource(core, craft)
    local source = addon.RecipeSources.of({ item = craft.pattern, spell = craft.spell }, core)
    if not source then
        return nil
    end
    local action
    if source.kind == "drop" and source.npc then
        action = { "spots", { spots = { "d" .. source.npc }, name = source.name } }
    else
        local npc = source.npc and addon.ItemSources.creature(source.npc)
        local place = npc and npc.place or addon.ProfessionAdvice.merchant(source.name)
        if place and place.map then
            action = { "place", addon.ItemSources.withName(place, display(addon.GameNames.npc(source.name))) }
        end
    end
    if action then
        action[3] = addon.L.specialization.recipeMap
    end
    return addon.RecipeSources.text(source), action, source
end

-- Who teaches a recipe that has no pattern, and how to get there.
local function recipeTrainer(core, path, craft)
    local T = addon.L.specialization
    local capital = addon.RewardRecipeMaterials.preferredCapital(core.platform)
    local place = addon.ProfessionAdvice.recipeTrainer(path.profession, craft.rank, nil, capital)
    if not place then
        return T.trainer
    end
    local name = display(addon.GameNames.npc(place.npc))
    local zone = display(addon.ItemSources.zoneName(core, place.map) or "")
    return T.trainerAt:format(name, zone),
        { "place", addon.ItemSources.withName(place, name), T.recipeMap },
        { kind = "trainer", name = place.npc, place = zone }
end

local function price(core, id, count)
    local seen = core.prices and core.prices:auction(id)
    return seen and addon.L.specialization.auctionPrice:format(core.prices:money(seen.price * count)) or nil
end

-- Where the character can gather a material itself, for "Dove farmare".
local function gathering(core, item)
    local skill, from = addon.GatheringAdvisor.source(item)
    if skill and addon.WorldGear.profession(core, skill) then
        local advisor = addon.GatheringAdvisor
        local zone = advisor.zones(core, advisor.goal(core, skill, nil, from))[1]
        return zone and { skill = skill, item = from, map = zone.map } or nil
    end
end

-- One thing a quest wants: how many there are, and how to get the others.
local function needStep(core, list, path, need, makes)
    local L = addon.L
    local T = L.specialization
    local held = math.min(need.count, addon.PieceCosts.held(core, need.item))
    local missing = need.count - held
    local step = add(list, T.get:format(need.count, itemName(core, need.item, need.name)), nil, missing == 0)
    step.note = L.guideRank:format(held, need.count)
    step.item, step.need = need.item, { have = held, need = need.count }
    if missing == 0 then
        return
    end
    local craft = need.craft
    if craft and makes then
        local own = addon.WorldGear.profession(core, path.profession)
        local rank = own and own.rank or 0
        local parts, actions = {}, {}
        local ready = learned(core, path.profession, craft)
        local early = rank < craft.rank
        local unread, source = ready == nil and not early, nil
        if unread then
            -- Known or not, only the window of the profession can tell.
            parts[1] = L.farmReadProfession:format(display(professionName(path.profession)))
            actions[1] = { "craft", path.profession, L.guideOpenProfession }
        elseif ready then
            parts[1] = T.canMake
            actions[1] = { "craft", path.profession, L.guideOpenProfession }
        else
            if early then
                parts[1] = T.rankFor:format(professionName(path.profession), craft.rank)
            end
            local text, action
            if craft.pattern and inBags(core, craft.pattern) then
                text = T.usePattern
            elseif craft.pattern then
                text, action, source = patternSource(core, craft)
            elseif not craft.taught then
                text, action, source = recipeTrainer(core, path, craft)
            end
            parts[#parts + 1] = text
            actions[1] = action
        end
        -- Nothing to do for it until the profession gets there.
        step.blocked = not ready and early
        step.craft = {
            spell = craft.spell,
            ready = ready,
            unread = unread,
            missing = missing,
            materials = craft.materials,
            source = source,
        }
        step.source = not ready and parts[1] and table.concat(parts, " · ") or nil
        parts[1] = parts[1] and table.concat(parts, " · ") .. "\n" or ""
        step.meta = parts[1] .. materials(core, craft, missing)
        step.actions = actions
    elseif craft then
        local makers = addon.ItemSources.makers(core, { profession = path.profession, spell = craft.spell })
        step.meta = addon.joined(
            makers ~= "" and L.itemStepMakers:format(makers) or T.noMakers,
            price(core, need.item, missing)
        )
        step.actions = { { "order", need.item, L.itemStepOrderOpen } }
    elseif need.spots then
        local places = addon.ItemSources.places({ spots = need.spots })
        local zone = places[1] and addon.ItemSources.zoneName(core, places[1].map)
        local enemy = display(addon.GameNames.npc(need.enemy, true))
        step.meta = addon.joined(
            (zone and T.enemyIn or T.enemy):format(enemy, zone and display(zone)),
            price(core, need.item, missing) or T.orAuction
        )
        step.actions = { { "spots", { spots = need.spots, name = need.name }, T.enemyMap } }
    else
        step.meta = addon.joined(T.kinds[need.kind], price(core, need.item, missing))
        step.gather = gathering(core, need.item)
        step.actions = { step.gather and { "gather", step.gather, L.gatherMapOpen } or nil }
    end
end

local function needsText(core, quest)
    local texts = {}
    for index, need in ipairs(quest.needs or {}) do
        local held = math.min(need.count, addon.PieceCosts.held(core, need.item))
        texts[index] = ("%d/%d %s"):format(held, need.count, itemName(core, need.item, need.name))
    end
    return texts[1] and table.concat(texts, ", ") or nil
end

-- Who else gives a quest that has several versions in different towns.
local function otherGiver(core, quest, id)
    local first = addon.QuestPlaces.start(id)
    for _, other in ipairs(quest.ids) do
        local place = other ~= id and addon.QuestPlaces.start(other)
        if place and place.npc and first and place.npc ~= first.npc then
            local zone = addon.ItemSources.zoneName(core, place.map)
            return addon.L.specialization.otherGiver:format(
                display(addon.GameNames.npc(place.npc)),
                display(zone or "")
            )
        end
    end
end

-- The quest to do now: to take, what it wants one by one, to hand in.
local function questNow(core, list, path, quest, id, makes, last)
    local L = addon.L
    local T = L.specialization
    local platform = core.platform
    local lead = addon.QuestLead.read(platform, id, quest.name)
    local map = lead.caption and { "quest", id, lead.caption }
    local dungeon = quest.dungeon and { "dungeon", quest.dungeon, L.itemStepDungeonOpen }
    local reward = last and T.reward:format(Specializations.name(path)) or nil
    if lead.stage == "offer" then
        local meta = addon.joined(lead.meta, otherGiver(core, quest, id))
        local word = quest.word and T.word:format(display(addon.GameNames.npc(Data.smith.npc)), quest.word)
        if word then
            meta = meta ~= "" and meta .. "\n" .. word or word
        end
        local step = add(list, lead.title, meta, false, map)
        step.note, step.lead, step.extra = lead.state, lead, word
    elseif quest.needs then
        add(list, L.itemStepTake:format(lead.name), nil, true).note = L.itemStepTaken
    end
    for _, need in ipairs(quest.needs or {}) do
        needStep(core, list, path, need, makes)
    end
    if lead.stage == "offer" then
        -- What only goes from one character to the other has nothing to do between.
        local work = quest.sign and T.sign
            or quest.dungeon
                and T.inside:format(display(addon.DungeonCatalogue.name(platform, quest.dungeon) or ""))
        if work or quest.needs or last then
            local step = add(
                list,
                (quest.needs and L.itemStepHandIn or L.itemStepFinish):format(lead.name),
                addon.joined(work, reward),
                false,
                dungeon
            )
            step.note, step.waiting = L.dungeonQuestStates.later, true
        end
    else
        local step = add(
            list,
            quest.needs and L.itemStepHandIn:format(lead.name) or lead.title,
            addon.joined(lead.stage == "active" and quest.sign and T.sign or lead.meta, reward),
            false,
            map,
            lead.stage == "active" and dungeon or nil
        )
        step.note, step.lead = lead.state, lead
        step.extra = lead.stage == "active" and quest.sign and T.sign or nil
    end
end

-- The quests of a path, in order: those behind, the one to do now with all it
-- wants, the ones after it in a line each.
local function questSteps(core, list, path, quests, makes)
    local L = addon.L
    local behind, ahead = {}, {}
    for index, quest in ipairs(quests) do
        local id, done = version(core, quest)
        local row = { quest = quest, id = id, last = index == #quests }
        local group = done and behind or ahead
        group[#group + 1] = row
    end
    local function name(row)
        return addon.QuestLead.name(core.platform, row.id, row.quest.name)
    end
    if #behind > shownQuests then
        local names = {}
        for index, row in ipairs(behind) do
            names[index] = name(row)
        end
        add(list, L.itemStepPassed:format(#behind), table.concat(names, ", "), true).note =
            L.itemStepPassedNote
    else
        for _, row in ipairs(behind) do
            add(list, name(row), nil, true).note = L.dungeonQuestStates.done
        end
    end
    local function line(row)
        local stage = addon.Navigation.questStage(core.platform, row.id)
        local step = add(
            list,
            L.itemStepFinish:format(name(row)),
            addon.joined(
                needsText(core, row.quest),
                row.last and L.specialization.reward:format(Specializations.name(path))
            ),
            false
        )
        step.note, step.waiting = L.dungeonQuestStates[stage or "later"], stage == nil
    end
    local hidden = #ahead > shownQuests + 2 and #ahead - shownQuests - 1 or 0
    for index, row in ipairs(ahead) do
        if index == 1 then
            questNow(core, list, path, row.quest, row.id, makes, row.last)
        elseif hidden == 0 or index <= shownQuests or index == #ahead then
            line(row)
        elseif index == shownQuests + 1 then
            local names = {}
            for at = index, #ahead - 1 do
                names[#names + 1] = name(ahead[at])
            end
            local step = add(list, L.itemStepMore:format(#names), table.concat(names, ", "), false)
            step.note, step.waiting = L.dungeonQuestStates.later, true
        end
    end
end

-- Whether the character still has to learn how to make what the path asks for.
local function plansNeeded(core, path)
    for _, quest in ipairs(path.plans or {}) do
        if quest.teaches and not learned(core, path.profession, { spell = quest.teaches }) then
            local _, done = version(core, quest)
            if not done then
                return true
            end
        end
    end
    return false
end

local function requirements(core, list, path, rank)
    local L = addon.L
    local own, skill = member(core), addon.WorldGear.profession(core, path.profession)
    local level = own and own.level
    if level then
        add(list, L.itemStepLevel:format(path.level), L.itemStepLevelNow:format(level), level >= path.level).gate =
            true
    end
    local now = skill and skill.rank or 0
    add(
        list,
        L.itemStepProfession:format(professionName(path.profession), rank),
        L.howToRankNow:format(now),
        now >= rank,
        { "leveling", path.profession, L.specialization.levelling }
    ).gate =
        true
end

-- The one who sets a smith on a way again, without its quests.
local function smithStep(core, list, path, done)
    local L = addon.L
    local T = L.specialization
    local name = display(addon.GameNames.npc(Data.smith.npc))
    local zone = display(addon.ItemSources.zoneName(core, Data.smith.map) or "")
    add(
        list,
        T.smith:format(name),
        T.smithMeta:format(zone, path[#path].word),
        done,
        { "place", addon.ItemSources.withName(Data.smith, name), L.howToMap }
    )
end

-- From one specialization to another: there is no way but to begin again. What
-- is left are the quests of a mastery never done.
local function changeSteps(core, list, path, forget, makes)
    local L = addon.L
    local T = L.specialization
    local profession = professionName(path.profession)
    if forget then
        add(list, T.forget:format(profession), T.forgetMeta, false).note = T.onlyToChange
        add(list, L.itemStepProfession:format(profession, math.max(path.rank, Data.again)), nil, false)
    else
        requirements(core, list, path, math.max(path.rank, Data.again))
    end
    local parent = path.parent and Data.paths[path.parent]
    if path[#path].word then
        smithStep(core, list, path, false)
    elseif parent then
        smithStep(core, list, parent, not forget and has(core, path.parent))
        if forget then
            questSteps(core, list, path, path, makes)
            return
        end
        local quest = path[#path]
        local lead = addon.QuestLead.read(core.platform, quest.ids[1], quest.name)
        local start = addon.QuestPlaces.start(quest.ids[1])
        add(
            list,
            T.again:format(display(addon.GameNames.npc(start and start.npc or lead.name))),
            T.againMeta:format(Specializations.name(path)),
            false,
            start and { "place", addon.ItemSources.withName(start, start.npc), L.howToMap }
        )
    elseif Data.book.professions[path.profession] then
        local zone = addon.ItemSources.zoneName(core, Data.book.map)
        local place = {
            map = Data.book.map,
            x = Data.book.x,
            y = Data.book.y,
            label = display(addon.GameNames.item(Data.book.name)),
        }
        add(
            list,
            T.book:format(place.label),
            T.bookMeta:format(display(zone or "")),
            false,
            { "place", place, L.howToMap }
        )
    end
end

-- The name of a path as the client writes it.
function Specializations.name(path)
    return display(path.special and addon.GameNames.recipe(path.name) or addon.GameNames.spell(path.name))
end

-- The other path of the same choice that the character has, by key.
local function rival(core, key, path)
    for _, other in ipairs(Data.order[path.profession]) do
        local row = Data.paths[other]
        if other ~= key and not row.special and row.parent == path.parent and has(core, other) then
            return other
        end
    end
end

-- Whether anything of the path is done already or in the journal.
local function begun(core, path)
    for _, quest in ipairs(path) do
        local id, done = version(core, quest)
        if done or addon.Navigation.questStage(core.platform, id) then
            return true
        end
    end
    return false
end

--- How a path stands: "learned", "closed" (another one is learned: `rival`),
--- "lost" (its quest is done but the profession was unlearned), "started" or
--- "open".
function Specializations.state(core, key)
    local path = Data.paths[key]
    local _, over = version(core, path[#path])
    if has(core, key) then
        return "learned"
    end
    local other = not path.special and rival(core, key, path)
    if other then
        return "closed", other
    elseif over then
        return "lost"
    end
    -- A mastery is closed also to who took the other way.
    if path.parent then
        other = rival(core, path.parent, Data.paths[path.parent])
        if other then
            return "closed", other
        end
    end
    return begun(core, path) and "started" or "open"
end

--- The guide of a path: { key, path, name, state, rival, steps, text, done,
--- total, finished, next }; `text` says what no step can do. Nil for a path that
--- does not exist.
function Specializations.read(core, key)
    local path = Data.paths[key]
    if not path then
        return nil
    end
    local L = addon.L
    local T = L.specialization
    local state, other = Specializations.state(core, key)
    local guide = {
        key = key,
        path = path,
        name = Specializations.name(path),
        state = state,
        rival = other,
        steps = {},
    }
    local list, makes = guide.steps, Specializations.makes(core)
    if state == "learned" then
        for _, quest in ipairs(path) do
            add(list, addon.QuestLead.name(core.platform, quest.ids[1], quest.name), nil, true)
        end
        add(list, (path.special and T.recipeLearned or T.learned):format(guide.name), nil, true)
        if key == "weaponsmith" then
            local taken
            for _, name in ipairs(Data.order[164]) do
                local row = Data.paths[name]
                taken = taken or row.parent == key and has(core, name) and name or nil
            end
            local open = taken or "swordsmith"
            add(
                list,
                T.mastery,
                T.masteryMeta:format(Data.paths[open].level, Data.paths[open].rank),
                taken ~= nil
            )
        end
    elseif Data.fixed[path.profession] and (state == "closed" or state == "lost") then
        guide.text = T.fixed
        if state == "lost" then
            requirements(core, list, path, path.rank)
        end
    elseif state == "closed" or state == "lost" then
        changeSteps(core, list, path, state == "closed", makes)
    else
        local plans = makes and plansNeeded(core, path) and path.plans or nil
        requirements(core, list, path, math.max(path.rank, plans and plans.rank or 0))
        local parent = path.parent and Data.paths[path.parent]
        if parent then
            local name = Specializations.name(parent)
            add(
                list,
                T.become:format(name),
                nil,
                has(core, path.parent),
                { "path", path.parent, T.becomeOpen }
            ).gate =
                true
        end
        local quests = {}
        for _, group in ipairs({ plans or {}, path }) do
            for _, quest in ipairs(group) do
                quests[#quests + 1] = quest
            end
        end
        questSteps(core, list, path, quests, makes)
    end
    guide.total, guide.done = #list, 0
    -- What can be done now, at the place `at`: a piece that waits for its rank
    -- leaves the turn to another piece, never to a later quest. With nothing to do
    -- the next step is the first one missing. The page, Panoramica and Guidami
    -- all show this one.
    local first, waits
    for index, step in ipairs(list) do
        if step.state == "done" then
            guide.done = guide.done + 1
        elseif not guide.at and not waits then
            waits = step.gate or first and not step.need
            guide.at = not waits and not step.blocked and index or nil
            first = first or step
        end
    end
    guide.next = guide.at and list[guide.at] or first
    guide.finished = state == "learned"
    return guide
end

--- Whether something a path asks for can be made, so that the choice between
--- making it and having it made means anything.
function Specializations.crafts(key)
    for _, quest in ipairs(Data.paths[key]) do
        for _, need in ipairs(quest.needs or {}) do
            if need.craft then
                return true
            end
        end
    end
    return false
end

--- What is left to do for a path, as the lines { name, value, done } of the
--- choice: what the guide of a path has in common with the others.
function Specializations.costs(core, guide)
    local T = addon.L.specialization.costs
    local path = guide.path
    if guide.state == "learned" then
        return { { T.mine, "", true } }
    end
    local own, skill = member(core), addon.WorldGear.profession(core, path.profession)
    local level, rank = own and own.level or 0, skill and skill.rank or 0
    local groups = { path }
    if Specializations.makes(core) and path.plans and plansNeeded(core, path) then
        groups = { path.plans, path }
    end
    local total, left, make, gather, dungeon = 0, 0, 0, 0, nil
    for _, group in ipairs(groups) do
        for _, quest in ipairs(group) do
            local _, over = version(core, quest)
            total = total + 1
            if not over then
                left = left + 1
                dungeon = dungeon or quest.dungeon
                for _, need in ipairs(quest.needs or {}) do
                    local missing = math.max(0, need.count - addon.PieceCosts.held(core, need.item))
                    if need.craft then
                        make = make + missing
                    else
                        gather = gather + missing
                    end
                end
            end
        end
    end
    local rows = {
        { T.need, T.needText:format(path.level, path.rank), level >= path.level and rank >= path.rank },
        { T.quests, T.questsText:format(left, total - left), left == 0 },
        { T.make, make > 0 and tostring(make) or T.none, make == 0 },
        { T.gather, gather > 0 and tostring(gather) or T.none, gather == 0 },
    }
    if dungeon then
        rows[#rows + 1] = { T.dungeon, display(addon.DungeonCatalogue.name(core.platform, dungeon) or "") }
    end
    return rows
end

-- What to show, and what was chosen ------------------------------------------------

--- Whether a path is shown: the rank is the one the game asks for, or the path
--- is already of the character.
function Specializations.shown(core, key)
    local path = Data.paths[key]
    local skill = path and addon.WorldGear.profession(core, path.profession)
    return path ~= nil
        and (skill ~= nil and skill ~= false and (skill.rank or 0) >= path.rank or has(core, key))
end

-- The specialization of the character in a profession: a mastery before the way
-- it stands on.
local function learnedOf(core, profession)
    local found
    for _, key in ipairs(Data.order[profession] or {}) do
        local path = Data.paths[key]
        if not path.special and has(core, key) and (not found or path.parent) then
            found = key
        end
    end
    return found
end

-- The paths of a profession to show, those that stand on `parent` only.
local function shownUnder(core, profession, parent)
    local keys = {}
    for _, key in ipairs(Data.order[profession] or {}) do
        local path = Data.paths[key]
        if not path.special and path.parent == parent and Specializations.shown(core, key) then
            keys[#keys + 1] = key
        end
    end
    return keys
end

--- The paths to choose among now: the ways of the profession or, for a
--- Weaponsmith, the masteries as soon as the rank allows one. With `all`, also
--- the way given up for it: who compares may want to know what it takes.
function Specializations.options(core, profession, all)
    local ways = shownUnder(core, profession, nil)
    for _, way in ipairs(ways) do
        local masteries = has(core, way) and shownUnder(core, profession, way) or {}
        if masteries[1] then
            for _, other in ipairs(all and ways or {}) do
                masteries[#masteries + 1] = other ~= way and other or nil
            end
            return masteries
        end
    end
    return ways
end

--- The path whose guide is open: the one chosen here, until the game says that
--- another one was learned since; else the learned one. Nil while there is
--- still to choose.
function Specializations.followed(core, profession)
    local own, mine = choices(core), learnedOf(core, profession)
    local guides = type(own.guides) == "table" and own.guides or {}
    local from = type(own.from) == "table" and own.from[profession] or nil
    local chosen = guides[profession]
    local path = Data.paths[chosen]
    if
        path
        and path.profession == profession
        and chosen ~= mine
        and (not mine or from == mine)
        and Specializations.shown(core, chosen)
    then
        return chosen
    end
    -- A Weaponsmith goes on with a mastery.
    if mine and shownUnder(core, profession, mine)[1] then
        return nil
    end
    return mine
end

--- Whether the character has a specialization of a profession, or follows one.
function Specializations.chosen(core, profession)
    return Specializations.followed(core, profession) ~= nil or learnedOf(core, profession) ~= nil
end

function Specializations.follow(core, key)
    local own, profession = choices(core, true), Data.paths[key].profession
    own.guides = type(own.guides) == "table" and own.guides or {}
    own.from = type(own.from) == "table" and own.from or {}
    own.guides[profession], own.from[profession] = key, learnedOf(core, profession)
end

--- The professions of a row of the page: two of them may be joined.
function Specializations.professions(row)
    local rows = row.id == "combined" and { row.fishing, row.cooking }
        or { row, row.farmingSkinning or row.gathering }
    local ids = {}
    for index, skill in ipairs(rows) do
        ids[index] = skill.id
    end
    return ids
end

--- The special quests to show of some professions.
function Specializations.specials(core, professions)
    local keys = {}
    for _, profession in ipairs(professions) do
        for _, key in ipairs(Data.order[profession] or {}) do
            if Data.paths[key].special and Specializations.shown(core, key) then
                keys[#keys + 1] = key
            end
        end
    end
    return keys
end

--- Whether there is anything to show of some professions: a choice, else the
--- special quests only.
function Specializations.any(core, professions)
    for _, profession in ipairs(professions) do
        if Specializations.options(core, profession)[1] then
            return true, false
        end
    end
    local special = Specializations.specials(core, professions)[1] ~= nil
    return special, special
end

--- The path to name for some professions: the followed one, the one under way,
--- the advised one, a special quest. Nil while nothing is shown.
function Specializations.first(core, professions)
    local started, advised
    for _, profession in ipairs(professions) do
        local followed = Specializations.followed(core, profession)
        if followed then
            return followed
        end
        local options = Specializations.options(core, profession)
        for _, key in ipairs(options) do
            started = started or Specializations.state(core, key) == "started" and key or nil
        end
        advised = advised or options[1] and (Specializations.advised(core, profession) or options[1])
    end
    return started or advised or Specializations.specials(core, professions)[1]
end

--- What Guidami puts before the ranks: the guide of the followed path and the
--- step to do now with its place in the list. Nil when nothing was chosen, when
--- it is learned or given up, and while the step waits for a level or a rank:
--- the profession goes on until then.
function Specializations.task(core, profession)
    local key = Specializations.followed(core, profession)
    local guide = key and Specializations.read(core, key)
    if not guide or not guide.at or guide.state == "learned" or guide.state == "closed" then
        return nil
    end
    return guide, guide.next, guide.at
end
