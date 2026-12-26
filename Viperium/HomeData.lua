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
    return { id = id, title = name and words[1]:format(name) or words[1], meta = words[2] }
end

--- The readings missing for the current character, in the order they matter:
--- { id, title, meta }. Empty until the character's professions are
--- known, so nothing is asked for by mistake.
function Data.missing(core)
    local private = core.private
    local record = private and type(private.record) == "function" and private:record()
    local profile = core.profiles and core.profiles:localProfile(core.character)
    local professions = profile and profile.professions and profile.professions.values
    if not record or not professions then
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
                unread[#unread + 1] = addon.Widgets.display(skill.name)
            end
        end
    end
    if not present(inventory.bank) and not present(record.bank) then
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
