-- Writes the guides of dungeons, raids and classes for the app for PC, from the
-- texts and the rules of the addon: desktop/ui/guides.json. Run by
-- scripts/generate_app_guides.py, which knows where the tools are.
--
-- The app draws blocks and knows nothing of what is in them, so that a guide can
-- change without a new app (docs in desktop/README.md, "Guides").
bit = require("bit")
local names = {}
for line in io.lines("catalogues/guide_item_names.tsv") do
    local id, name = line:match("^(%d+)\t(.+)$")
    names[tonumber(id)] = name
end

local addon = {}
assert(loadfile("tests/database.lua"))()()
for line in io.lines("Viperium/Viperium.toc") do
    if line:match("%.lua$") and line ~= "Main.lua" then
        assert(loadfile("Viperium/" .. line))("Viperium", addon)
    end
end
local L = addon.L
local Catalogue, Dungeons, Route = addon.DungeonCatalogue, addon.DungeonGuide, addon.DungeonRoute
local Classes, Quests, Diagram = addon.ClassGuide, addon.ClassGuideQuests, addon.DungeonGuideDiagram
-- No client here: every name is the one written in the guides.
local platform = {
    api = {},
    read = function() end,
    plain = function(_, value)
        return value
    end,
}

-- JSON --------------------------------------------------------------------------

local escapes = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n" }
local function json(value)
    local kind = type(value)
    if kind == "string" then
        assert(not value:find("[{|}]"), "unresolved text: " .. value)
        return '"' .. value:gsub('[%c"\\]', escapes) .. '"'
    elseif kind == "number" then
        return (("%.4f"):format(value):gsub("0+$", ""):gsub("%.$", ""))
    elseif kind == "boolean" then
        return tostring(value)
    end
    local parts = {}
    if #value > 0 or next(value) == nil then
        for index, child in ipairs(value) do
            parts[index] = json(child)
        end
        return "[" .. table.concat(parts, ",") .. "]"
    end
    local keys = {}
    for key in pairs(value) do
        keys[#keys + 1] = key
    end
    table.sort(keys)
    for index, key in ipairs(keys) do
        parts[index] = json(key) .. ":" .. json(value[key])
    end
    return "{" .. table.concat(parts, ",") .. "}"
end

-- Blocks ------------------------------------------------------------------------

local function add(list, kind, fields)
    fields.t = kind
    list[#list + 1] = fields
end
local function title(list, text)
    add(list, "title", { text = text })
end
local function say(list, text, muted)
    add(list, "text", { text = text, muted = muted })
end
local function number(value)
    return (("%.1f"):format(value):gsub("%.0$", ""):gsub("%.", ","))
end

-- Numbered steps, or rows with a sign before them.
local function steps(texts, from, sign, tone)
    local rows = {}
    for index = from or 1, #texts do
        rows[#rows + 1] = { text = texts[index], sign = sign, tone = tone, n = not sign and #rows + 1 or nil }
    end
    return { rows = rows }
end

local function cards(list, entries)
    local rows = {}
    for index, card in ipairs(entries) do
        rows[index] = {
            name = Dungeons.spell(platform, card),
            text = card.advice,
            sign = card.action,
            chip = L.dungeonGuideActions[card.action],
            tone = Dungeons.actions[card.action],
        }
    end
    if #rows > 0 then
        add(list, "cards", { rows = rows })
    end
end

-- A drawing in shares of its sides (format in DungeonGuideDiagram.lua). `names`
-- are the encounters by ID, with the number of their page.
local function drawing(source, encounters, boss)
    local result =
        { ground = source.ground or "stone", height = source.height or 190, shapes = {}, tokens = {} }
    local picture = source.picture
    if picture then
        result.picture = { picture[1], picture[2], picture[3], picture[4], picture[5] }
    elseif source.plan then
        result.plan = {}
        for index, stroke in ipairs(source.plan) do
            result.plan[index] =
                { width = stroke.width, points = stroke.points, tint = stroke.tint, over = stroke.over }
        end
    end
    for index, row in ipairs(source.shapes) do
        local kind = row[1]
        result.shapes[index] = {
            kind = kind,
            x = row[2],
            y = row[3],
            width = row[4],
            height = row[5],
            tint = row[6],
            flip = kind ~= "wall" and row[7] or nil,
            opacity = kind == "wall" and row[7] or nil,
        }
        if type(row[6]) == "table" then
            result.shapes[index].tint = "frame"
        end
    end
    local named = {}
    for index, row in ipairs(source.tokens) do
        local kind = row[1]
        local token = { x = row[2], y = row[3], n = row.number, mark = row[4], tint = row.color }
        if type(kind) == "number" then
            local found = encounters and encounters[kind]
            token.sign, token.tint, token.page = "kill", "boss", found and found.page
            token.text = row.text or found and found.name
        elseif kind == "spell" then
            local name = Classes.spell(platform, row.spell)
            token.sign, token.text = nil, name
            token.note = row.text ~= "" and row.text ~= name and row.text or nil
            token.spell = true
        else
            token.sign = kind
            token.text = row.text or not named[kind] and L.dungeonGuideTokens[kind] or nil
            named[kind] = true
        end
        if token.text == "" then
            token.text = nil
        end
        result.tokens[index] = token
    end
    if source.boss then
        table.insert(result.tokens, {
            sign = "kill",
            tint = "boss",
            large = true,
            x = source.boss,
            y = source.bossY or 0.5,
            text = boss,
        })
    end
    return result
end
local function draw(list, source, encounters, boss)
    local block = drawing(source, encounters, boss)
    add(list, "drawing", block)
end

-- Dungeons and raids ------------------------------------------------------------

local roles = { { "tank", "tank" }, { "healer", "heal" }, { "damage", "melee" } }

local function overview(key, guide, encounters)
    local blocks = {}
    if guide.about then
        say(blocks, guide.about)
    end
    for _, part in ipairs(guide.parts or {}) do
        title(blocks, part[1])
        local left, right = {}, {}
        add(left, "steps", steps(part, 2))
        draw(right, part.draw, encounters)
        add(blocks, "beside", { left = left, right = right })
    end
    local route, tips = {}, {}
    if #guide.route > 0 then
        title(route, L.dungeonGuideRoute)
        add(route, "steps", steps(guide.route))
    end
    if #guide.tips > 0 then
        title(tips, L.dungeonGuideTips)
        add(tips, "steps", steps(guide.tips, 1, "watch"))
    end
    if #route > 0 and #tips > 0 then
        add(blocks, "beside", { left = route, right = tips })
    else
        for _, block in ipairs(#route > 0 and route or tips) do
            blocks[#blocks + 1] = block
        end
    end
    -- A guide without maps of its own takes those of Seguimi.
    local walk = not guide.parts and addon.DungeonWalkData[key]
    if walk then
        local seen = {}
        local function level(name, text)
            local source = walk.levels[name]
            local view = getmetatable(source)
            source = view and view.__index or source
            if not seen[source] and #source.tokens > 0 then
                seen[source] = true
                title(blocks, text)
                draw(blocks, source, encounters)
            end
        end
        for _, floor in ipairs(walk.floors or {}) do
            level(floor[1], floor[2])
        end
        for _, step in ipairs(walk.steps) do
            level(step.level, "La mappa")
        end
    end
    say(blocks, L.dungeonGuideSource, true)
    return blocks
end

local function encounter(stop, encounters)
    local boss, blocks = stop.guide, {}
    if not boss then
        return { { t = "text", text = L.dungeonGuideMissingText } }
    end
    say(blocks, boss.summary)
    local rows = {}
    for index, role in ipairs(roles) do
        rows[index] = {
            sign = role[2],
            tone = role[1],
            label = L.dungeonGuideRoleNames[role[1]],
            text = boss.roles[role[1]] or L.dungeonGuidePlans[boss.plan][index + 1],
        }
    end
    local words = {}
    title(words, L.dungeonGuideRoles)
    add(words, "steps", { rows = rows })
    local function advice(list)
        if boss.steps then
            title(list, L.dungeonGuideSteps)
            add(list, "steps", steps(boss.steps))
        end
        if boss.mistakes then
            title(list, L.dungeonGuideMistakes)
            add(list, "steps", steps(boss.mistakes, 1, "watch", "danger"))
        end
    end
    if boss.phases then
        local right = {}
        advice(right)
        if #right > 0 then
            add(blocks, "beside", { left = words, right = right })
        else
            for _, block in ipairs(words) do
                blocks[#blocks + 1] = block
            end
        end
        for _, phase in ipairs(boss.phases) do
            title(blocks, phase.title)
            local left, picture = {}, {}
            say(left, phase.text)
            cards(left, phase.abilities)
            draw(picture, phase.draw, encounters, stop.name)
            add(blocks, "beside", { left = left, right = picture })
        end
    else
        advice(words)
        local picture = {}
        title(picture, L.dungeonGuidePositions)
        draw(picture, boss.draw or Diagram.scenes[boss.plan], encounters, stop.name)
        add(blocks, "beside", { left = words, right = picture })
    end
    if #boss.common > 0 then
        title(blocks, boss.phases and L.dungeonGuideAlways or L.dungeonGuideAbilities)
        cards(blocks, boss.common)
    end
    say(blocks, L.dungeonGuideSource, true)
    return blocks
end

local function dungeons()
    local list = {}
    for _, entry in ipairs(Catalogue.journal()) do
        local guide, stops = Dungeons.get(entry.key), Route.stops(entry.key)
        local encounters, bosses = {}, {}
        for _, stop in ipairs(stops) do
            if stop.kind == "boss" then
                bosses[#bosses + 1] = stop
                encounters[stop.group.id] = { page = #bosses - 1, name = stop.name }
            end
        end
        local result = {
            key = entry.key,
            name = entry.name,
            raid = entry.raid or nil,
            low = entry.low,
            high = entry.high,
            cover = "Cover" .. entry.key:sub(1, 1):upper() .. entry.key:sub(2),
            overview = overview(entry.key, guide, encounters),
            bosses = {},
        }
        if #guide.mobs > 0 then
            result.mobs = {}
            cards(result.mobs, guide.mobs)
            say(result.mobs, L.dungeonGuideSource, true)
        end
        for index, stop in ipairs(bosses) do
            result.bosses[index] = {
                name = stop.name,
                about = Route.about(stop),
                rare = stop.group.rare or nil,
                blocks = encounter(stop, encounters),
            }
        end
        list[#list + 1] = result
    end
    return list
end

-- Classes -----------------------------------------------------------------------

local function spell(classID, id)
    return (Quests.spell(platform, classID, id))
end
local missing = {}
local function item(id)
    missing[id] = names[id] == nil or nil
    return names[id] or "?"
end
local function stat(key)
    return L.classGuideStatNames[key] or L.upgradeStats[key]
end

local function flow(list, classID, entries)
    local rows = {}
    for index, step in ipairs(entries) do
        local ids, shown = type(step[1]) == "table" and step[1] or { step[1] }, {}
        for place, id in ipairs(ids) do
            shown[place] = step.item and item(id) or spell(classID, id)
        end
        rows[index] = { names = shown, text = step[2] }
    end
    add(list, "flow", { rows = rows })
end

-- The talents in words: three lists for a final build, one point after the other
-- for who is levelling.
local function talents(classID, layout)
    local blocks, trees = {}, addon.ClassTalents[classID]
    local known = {}
    for index, tree in ipairs(trees) do
        for _, talent in ipairs(tree) do
            known[talent[1]] =
                { name = talent[2], most = talent[5], tree = L.classGuideTrees[classID][index] }
        end
    end
    if layout.order then
        local rows, level, taken = {}, 10, {}
        for _, step in ipairs(layout.order) do
            local talent, last = known[step[1]], level + step[2] - 1
            taken[step[1]] = (taken[step[1]] or 0) + step[2]
            rows[#rows + 1] = {
                level = level == last and tostring(level) or level .. "-" .. last,
                name = talent.name,
                rank = taken[step[1]] .. "/" .. talent.most,
                text = talent.tree,
            }
            level = last + 1
        end
        add(blocks, "levels", { rows = rows })
        return blocks
    end
    local ranks, columns = Classes.ranks(classID, layout, 60), {}
    for index, tree in ipairs(trees) do
        local rows, points = {}, 0
        for _, talent in ipairs(tree) do
            local rank = ranks[talent[1]]
            if rank then
                points = points + rank
                rows[#rows + 1] = { name = talent[2], rank = rank .. "/" .. talent[5] }
            end
        end
        columns[index] = { name = L.classGuideTrees[classID][index], points = points, rows = rows }
    end
    add(blocks, "talents", { trees = columns })
    return blocks
end

local function choice(list, text, options)
    if #options == 1 then
        title(list, text)
        for _, block in ipairs(options[1].blocks) do
            list[#list + 1] = block
        end
    else
        add(list, "choice", { text = text, options = options })
    end
end

local function rotation(classID, source)
    local blocks, phases = {}, {}
    for _, event in ipairs((Classes.timeline(source))) do
        if event.phase or #phases == 0 then
            phases[#phases + 1] = { name = event.phase, rows = {} }
        end
        local rows = phases[#phases].rows
        local name = spell(classID, event.spell)
        rows[#rows + 1] = { name = event.free and L.classGuideFree:format(name) or name, text = event.note }
    end
    add(blocks, "phases", { rows = phases })
    return blocks
end

local draws = {}

function draws.overview(list, classID, build)
    say(list, build.about)
    flow(list, classID, build.flow)
    title(list, L.classGuideRules)
    local rows = {}
    for index, rule in ipairs(build.rules) do
        rows[index] = { n = index, head = rule[2], text = rule[3] }
    end
    add(list, "steps", { rows = rows })
    title(list, L.classGuideMistakes)
    rows = {}
    for index, mistake in ipairs(build.mistakes) do
        rows[index] = { text = mistake[2], instead = mistake[3] }
    end
    add(list, "mistakes", { rows = rows })
end

function draws.talents(list, classID, build)
    local options = {}
    for index, layout in ipairs(build.layouts) do
        options[index] = { name = layout[1], blocks = talents(classID, layout) }
    end
    choice(list, L.classGuideTree, options)
    title(list, L.classGuideWhy)
    local rows = {}
    for index, reason in ipairs(build.why) do
        rows[index] = { name = spell(classID, reason[1]), text = reason[2] }
    end
    add(list, "cards", { rows = rows })
end

function draws.rotation(list, classID, build)
    local options = {}
    for index, row in ipairs(build.rotations) do
        options[index] = { name = row[1], blocks = rotation(classID, row[2]) }
    end
    choice(list, L.classGuideFight, options)
    title(list, L.classGuidePriority)
    local described, seen, rows = {}, {}, {}
    for _, row in ipairs(build.spells or {}) do
        described[row[1]] = row
    end
    for index, row in ipairs(build.priority) do
        local about = not seen[row[1]] and described[row[1]]
        seen[row[1]] = true
        rows[index] = {
            n = index,
            head = spell(classID, row[1]),
            text = row[2],
            chip = row.from and L.classGuideFrom:format(row.from) or nil,
            note = about and about[3] or nil,
        }
    end
    add(list, "steps", { rows = rows })
    rows = {}
    for _, row in ipairs(build.spells or {}) do
        if not seen[row[1]] then
            rows[#rows + 1] = { name = spell(classID, row[1]), chip = row[2], tone = "grey", text = row[3] }
        end
    end
    if #rows > 0 then
        title(list, L.classGuideSpells)
        add(list, "cards", { rows = rows })
    end
    if build.ladder then
        title(list, L.classGuideLadder)
        rows = {}
        for index, row in ipairs(build.ladder) do
            rows[index] = { level = tostring(row[1]), name = spell(classID, row[2]) }
        end
        add(list, "levels", { rows = rows })
    end
end

function draws.play(list, classID, build)
    for _, part in ipairs(build.play) do
        title(list, part[1])
        local words = {}
        for index = 2, #part do
            say(words, part[index])
        end
        if part.flow then
            flow(list, classID, part.flow)
        end
        if part.draw then
            local picture = {}
            draw(picture, Classes.scene(part, build))
            add(list, "beside", { left = words, right = picture })
        else
            for _, block in ipairs(words) do
                list[#list + 1] = block
            end
        end
    end
end

function draws.versus(list, _, build)
    local rows = {}
    for index, row in ipairs(build.versus) do
        local threat = Classes.threats[row[1]]
        local name = Classes.spell(platform, threat[1])
        rows[index] = {
            name = L.classGuideClassNames[row[1]],
            class = row[1],
            tone = "red",
            chip = L.classGuideFear:format(name ~= "" and name or threat[2]),
            text = row[2],
        }
    end
    add(list, "cards", { rows = rows })
end

local function caps(list, limits, texts)
    local rows = {}
    for _, cap in ipairs({
        { limits.hit, texts.hit, "hit" },
        { limits.expertise, texts.expertise or L.classGuideExpertiseCap, "expertise" },
    }) do
        if cap[1] then
            rows[#rows + 1] = { name = stat(cap[3]), text = cap[2]:format(number(cap[1])) }
        end
    end
    if #rows > 0 then
        title(list, L.classGuideCaps)
        add(list, "cards", { rows = rows })
    end
end

function draws.gear(list, classID, build)
    if build.model then
        -- The weights are those of a character of 60; the caps, of who levels up.
        local level = build.below and build.below - 1 or 60
        local rows, weapon, limits = Classes.stats(classID, build.model, level)
        local notes = build.statNotes
        if weapon then
            add(list, "cards", {
                rows = {
                    { name = L.upgradeStats.weaponDps, text = notes.weaponDps or L.classGuideWeaponNote },
                },
            })
            say(list, L.classGuideWeapon:format(number(weapon), stat(rows[1].stat)), true)
        end
        title(list, L.classGuideStatsTitle)
        local shown, few = {}, {}
        for _, row in ipairs(rows) do
            local group = row.rare and few or shown
            group[#group + 1] =
                { name = stat(row.stat), value = math.floor(row.share * 100 + 0.5), text = notes[row.stat] }
        end
        add(list, "stats", { rows = shown })
        if #few > 0 then
            title(list, L.classGuideStatsRare)
            say(list, L.classGuideStatsRareNote, true)
            add(list, "stats", { rows = few })
        end
        caps(list, limits, {
            hit = level < 60 and L.classGuideHitCapLevelling or L.classGuideHitCap,
            expertise = level < 60 and L.classGuideExpertiseCapLevelling or nil,
        })
    else
        say(list, L.classGuideStatsOrder)
        local rows = {}
        for index, row in ipairs(build.stats) do
            rows[index] = { n = index, head = stat(row[1]), text = row[2] }
        end
        add(list, "steps", { rows = rows })
        caps(list, build.caps, { hit = L.classGuideHitCapPlayers })
    end
    title(list, L.classGuideKit)
    say(
        list,
        build.mode == "pvp" and L.classGuideKitPvp
            or build.below and L.classGuideKitLevelling
            or L.classGuideKitIntro
    )
    local rows = {}
    for index, row in ipairs(build.kit) do
        rows[index] = { name = item(type(row[1]) == "table" and row[1].Horde or row[1]), text = row[2] }
    end
    add(list, "cards", { rows = rows })
end

local chapters = { "overview", "talents", "rotation", "play", "versus", "gear" }

local function builds(classID, mode)
    local list = {}
    for _, build in ipairs(Classes.get(classID).builds) do
        if (build.mode or "pve") == mode then
            local result = { name = build.name, chapters = {} }
            for _, key in ipairs(chapters) do
                if key ~= "versus" or build.versus then
                    local blocks = {}
                    draws[key](blocks, classID, build)
                    say(blocks, L.classGuideSource, true)
                    table.insert(result.chapters, { name = L.classGuideSections[key][1], blocks = blocks })
                end
            end
            list[#list + 1] = result
        end
    end
    return list
end

-- Class quests --------------------------------------------------------------------

local races = { [2] = "Orc", [5] = "Undead", [6] = "Tauren", [8] = "Troll", [34] = "Skyborne" }
local function raceNames(list)
    local shown = {}
    for index, id in ipairs(list) do
        shown[index] = assert(races[id], "race " .. id)
    end
    return table.concat(shown, ", ")
end

local function where(place)
    if not place then
        return nil
    end
    local zone = place.map and L.rewardProfessionZones[place.map]
    local parts = { place.npc or zone }
    if place.npc then
        parts[2] = zone
    end
    return #parts > 0 and table.concat(parts, " · ") or nil
end

local function questStep(classID, step)
    local rows, facts, lines = { name = step[2] }, {}, {}
    local function tell(name, text)
        if text then
            facts[#facts + 1] = { name = name, text = text }
        end
    end
    local givers, seen = {}, {}
    for _, id in ipairs(Quests.ids(step)) do
        local giver = where(addon.QuestPlaces.start(id))
        if giver and not seen[giver] and #givers < 3 then
            givers[#givers + 1], seen[giver] = giver, true
        end
    end
    tell(L.classQuestFrom, #givers > 0 and table.concat(givers, L.classQuestOr) or nil)
    tell(L.classQuestTo, not step.get and where(addon.QuestPlaces.finish(Quests.ids(step)[1])) or nil)
    tell(
        L.classQuestWho,
        step.dungeon and L.classQuestInside:format(Catalogue.names(step.dungeon)[1])
            or step.group and L.classQuestGroups[step.group]
    )
    local function answers(notes, into)
        for _, key in ipairs(Quests.answers) do
            if notes[key] then
                into[#into + 1] = { name = L.classQuestAnswers[key], text = notes[key] }
            end
        end
    end
    local own = { text = step[3], facts = {} }
    answers(step, own.facts)
    lines[1] = own
    for _, part in ipairs(Quests.parts(step)) do
        local line = { text = part[1], sign = "arrow", facts = {} }
        answers(part, line.facts)
        lines[#lines + 1] = line
    end
    if step.warn then
        lines[#lines + 1] = { text = step.warn, sign = "watch", tone = "danger", facts = {} }
    end
    if step.lost then
        lines[#lines + 1] = { text = L.classQuestLost:format(step.lost), sign = "arrow", facts = {} }
    end
    local needs = {}
    for _, entry in ipairs(step.items or {}) do
        needs[#needs + 1] = entry[2] > 1 and L.classQuestCount:format(entry[2], item(entry[1]))
            or item(entry[1])
    end
    for _, id in ipairs(step.spells or {}) do
        needs[#needs + 1] = spell(classID, id)
    end
    rows.facts, rows.lines, rows.needs = facts, lines, needs
    rows.level = step.level and L.classGuideFrom:format(step.level) or nil
    return rows
end

local function reward(classID, entry)
    local name = entry.item and item(entry.item)
        or entry.spell and spell(classID, entry.spell)
        or entry.name
        or L.classQuestOther
    return {
        name = name,
        text = entry[1],
        chip = entry.races and raceNames(entry.races) or nil,
        tone = "grey",
    }
end

local function quests(classID)
    local list = {}
    for _, row in ipairs(Quests.list(classID)) do
        local chain, blocks, always, chosen = row.chain, {}, {}, {}
        say(blocks, chain.about)
        for _, entry in ipairs(chain.rewards) do
            table.insert(entry.choice and chosen or always, reward(classID, entry))
        end
        for _, group in ipairs({ { L.classQuestRewards, always }, { L.classQuestChoice, chosen } }) do
            if #group[2] > 0 then
                title(blocks, group[1])
                add(blocks, "cards", { rows = group[2] })
            end
        end
        if chain.bring then
            title(blocks, L.classQuestBring)
            local rows = {}
            for index, entry in ipairs(chain.bring) do
                local name = item(entry.item)
                rows[index] = {
                    name = (entry.count or 1) > 1 and L.classQuestCount:format(entry.count, name) or name,
                    text = entry[1],
                }
            end
            add(blocks, "cards", { rows = rows })
        end
        local options = {}
        for index, path in ipairs(row.paths) do
            local rows = {}
            for place, step in ipairs(path.steps) do
                rows[place] = questStep(classID, step)
            end
            options[index] = {
                name = path.name or path.races and raceNames(path.races) or L.classQuestWay:format(index),
                blocks = { { t = "quests", rows = rows } },
            }
        end
        choice(blocks, "I passi", options)
        if chain.tips then
            title(blocks, L.classQuestTips)
            add(blocks, "steps", steps(chain.tips, 1, "watch"))
        end
        say(blocks, L.classQuestSource, true)
        list[#list + 1] = {
            name = chain.name,
            level = chain.level,
            about = L.classQuestGroups[chain.group],
            races = chain.races and raceNames(chain.races) or nil,
            blocks = blocks,
        }
    end
    return list
end

local function classList()
    local list = {}
    for _, classID in ipairs(Classes.classes()) do
        local color = addon.Theme.classColor(classID)
        list[#list + 1] = {
            id = classID,
            name = L.classGuideClassNames[classID],
            color = ("#%02x%02x%02x"):format(
                color[1] * 255 + 0.5,
                color[2] * 255 + 0.5,
                color[3] * 255 + 0.5
            ),
            cover = Classes.get(classID).cover,
            pve = builds(classID, "pve"),
            pvp = builds(classID, "pvp"),
            quests = quests(classID),
        }
    end
    table.sort(list, function(a, b)
        return a.name < b.name
    end)
    return list
end

local text = json({ format = 1, dungeons = dungeons(), classes = classList() })
if next(missing) then
    local ids = {}
    for id in pairs(missing) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    error("no name for the items " .. table.concat(ids, " "), 0)
end
io.write(text, "\n")
