local _, addon = ...
local L = addon.L
local Data = {}
addon.HomeData = Data

-- What the addon still has to read from this character: windows the client
-- only shows when the player opens them. Each entry goes away with its
-- reading, and only what an existing page uses is ever asked for.

-- Professions with recipes, in the order they are named.
local crafts = { 165, 164, 197, 171, 202, 333, 185, 129 }
local LEATHERWORKING = 165

local function present(value)
    return type(value) == "table"
end

local function names(list)
    local text = list[#list]
    if #list > 1 then
        text = L.homeAnd:format(table.concat(list, ", ", 1, #list - 1), text)
    end
    return text
end

local function entry(id, name)
    local words = L.homeData[id]
    return { id = id, title = name and words[1]:format(name) or words[1], meta = words[2], button = words[3] }
end

local function bankRead(record)
    return present(record.farmInventory) and present(record.farmInventory.bank) or present(record.bank)
end

-- What is saved of the character, its profile and its professions; nil while
-- one of them is not known yet.
local function known(core)
    local private = core.private
    local record = private and type(private.record) == "function" and private:record()
    local profile = core.profiles and core.profiles:localProfile(core.character)
    local professions = profile and profile.professions and profile.professions.values
    if record and professions then
        return record, profile, professions
    end
end

--- The readings missing for the current character, in the order they matter:
--- { id, title, meta }. Empty until the character's professions are
--- known, so nothing is asked for by mistake.
function Data.missing(core)
    local record, profile, professions = known(core)
    if not record then
        return {}
    end
    local learned = {}
    for _, skill in ipairs(professions) do
        learned[skill.id] = skill
    end
    local rows, unread, crafting = {}, {}, false
    local inventory = present(record.farmInventory) and record.farmInventory or {}
    local captures = core.activities and core.activities:professionCaptures() or {}
    local recipes = present(profile.recipes) and profile.recipes or {}
    for _, id in ipairs(crafts) do
        local skill = learned[id]
        if skill then
            crafting = true
            -- Crafts and lessons retire a capture until the next open, which the
            -- page of the profession asks for: here only a window never read.
            if not captures[id] and not present(recipes[id]) then
                unread[#unread + 1] = addon.Widgets.display(addon.GameNames.profession(skill.name))
            end
        end
    end
    if not bankRead(record) then
        rows[#rows + 1] = entry("bank")
    end
    if #unread > 0 then
        rows[#rows + 1] = entry("professions", names(unread))
    end
    -- Only the Leatherworking guide asks for a first look at the mail.
    local faction = core.platform:read(core.platform.api.UnitFactionGroup, "player")
    if learned[LEATHERWORKING] and faction == "Horde" and not present(inventory.mailbox) then
        rows[#rows + 1] = entry("mailbox")
    end
    local prices = core.prices
    local store = crafting and prices and prices:store()
    if store and not next(store.items) and not prices:external() then
        rows[#rows + 1] = entry("auction")
    end
    return rows
end

-- "Primi passi" ------------------------------------------------------------------

-- One word for each character, kept in the settings of this PC: the steps are
-- "shown", the invite to Discord was "linked" too, or they are "over" for good.
local function phases(core)
    local settings = core.settings
    if type(settings) ~= "table" or not core.character then
        return nil
    end
    settings.firstSteps = type(settings.firstSteps) == "table" and settings.firstSteps or {}
    return settings.firstSteps
end

--- What a character new to the addon does first, on top of Panoramica: the
--- readings `missing`, the guides to follow (`unfollowed`), the guild's Discord.
--- Only for who opens the page without the bank ever read, and until nothing is
--- left. `reading`: what is there may still change. { id, title, meta, button }.
function Data.steps(core, missing, unfollowed, reading)
    local all, record = phases(core), known(core)
    if not all or not record or all[core.character] == "over" then
        return {}
    end
    local phase = all[core.character]
    if not phase then
        phase = bankRead(record) and "over" or "shown"
        all[core.character] = phase
        if phase == "over" then
            return {}
        end
    end
    local rows, discord = {}, core.discord
    for index, row in ipairs(missing) do
        rows[index] = row
    end
    if unfollowed and not reading then
        rows[#rows + 1] = entry("guides")
    end
    if phase ~= "linked" and discord and discord:link("D") and discord:ownName() == "" then
        rows[#rows + 1] = entry("discord")
    end
    if #rows == 0 and not reading then
        all[core.character] = "over"
    end
    return rows
end

--- The invite was opened: that step is done.
function Data.linked(core)
    local all = phases(core)
    if all and all[core.character] == "shown" then
        all[core.character] = "linked"
    end
end

--- "Nascondi": what is missing goes back to the bottom of the page.
function Data.endSteps(core)
    local all = phases(core)
    if all then
        all[core.character] = "over"
    end
end
