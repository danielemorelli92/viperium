-- Who in the guild makes an item of the game (MakersTooltip).
local addon, World, equal, test = ...
local Game = assert(loadfile("tests/game.lua"))()

local function start()
    local post
    local game = Game.start(addon, World, {
        guild = true,
        before = function(game)
            local env = game.env
            env.TooltipDataProcessor = {
                AddTooltipPostCall = function(_, run)
                    post = run
                end,
            }
            env.Enum = setmetatable({ TooltipDataType = { Item = 0 } }, { __index = env.Enum })
        end,
    })
    local tip, core = game.env.GameTooltip, game.core
    core.settings.gainRows = false
    function tip:AddLine(text)
        self.said[#self.said + 1] = text
    end
    function tip:AddDoubleLine(left, right)
        self.said[#self.said + 1] = left .. ": " .. right
    end
    local function hover(id)
        tip.said = {}
        post(tip, { id = id })
        return (table.concat(tip.said, "; "):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
    end
    return game, hover
end

local function guildOf(core, count)
    local members, makes = {}, {}
    for index = 1, count do
        local guid = "Player-1-0000000" .. index
        members[index] = {
            guid = guid,
            target = ("Gildano%d"):format(index),
            presence = index % 2 == 0 and "memberStatusOnline" or "memberStatusOffline",
        }
        core.roster.members[guid], makes[guid] = members[index], {}
    end
    core.roster.namedMembers = members
    local reads = 0
    function core.profiles:memberProfile(guid) -- luacheck: ignore 212
        reads = reads + 1
        local values = {}
        for spell, item in pairs(makes[guid] or {}) do
            values[spell] = { name = "Ricetta", output = { item = item } }
        end
        return { recipes = { [197] = { name = "Tailoring", values = values } } }
    end
    return members, makes, function()
        return reads
    end
end

test("makers: who is online comes first, three names at most, and nothing when nobody can", function()
    local game, hover = start()
    local core = game.core
    local members, makes, reads = guildOf(core, 6)
    makes[members[1].guid] = { [10] = 500 }
    makes[members[2].guid] = { [10] = 500, [11] = 500, [12] = 700 }
    makes[members[3].guid] = { [10] = 500 }
    makes[members[4].guid] = { [10] = 500 }
    equal(hover(500), "", "the first time it only begins to read")
    game.tick(1)
    equal(hover(500), "Lo fanno: Gildano2, Gildano4, Gildano1 e un altro")
    equal(hover(700), "Lo fa: Gildano2")
    equal(hover(900), "")
    makes[members[5].guid] = { [10] = 500 }
    local before = reads()
    for _ = 1, 50 do
        hover(500)
    end
    game.tick(1)
    equal(reads(), before, "nothing is read again until a recipe changes")
    core.crafting:invalidateCatalogue()
    hover(500)
    game.tick(1)
    equal(reads(), before, "nor right after the last time")
    game.tick(30)
    hover(500)
    game.tick(1)
    equal(hover(500), "Lo fanno: Gildano2, Gildano4, Gildano1 e altri 2")
    -- Who leaves the guild is no longer named.
    core.roster.members[members[2].guid] = nil
    equal(hover(700), "")
    core.settings.makersRow = false
    equal(hover(500), "")
end)

test("makers: a guild with many recipes is read a slice at a time", function()
    local game, hover = start()
    local core = game.core
    local members, makes = guildOf(core, 4)
    for index, member in ipairs(members) do
        for spell = 1, 300 do
            makes[member.guid][spell] = index * 1000 + spell
        end
    end
    hover(4001)
    local makers, beats = game.ui.wishCapture.makers, 0
    while makers.scan do
        makers:step()
        beats = beats + 1
    end
    equal(beats, 4)
    equal(hover(4001), "Lo fa: Gildano4")
end)
