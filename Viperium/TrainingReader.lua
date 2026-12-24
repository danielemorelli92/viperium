local _, addon = ...
local Data = addon.TrainingData
local Reader = {}
addon.TrainingReader = Reader
local limit, maximumMoney = 512, 9007199254740991

local function rankText(platform, value)
    value = platform:plain(value)
    return type(value) == "string" and addon.trim(value):gsub("^%((.*)%)$", "%1") or ""
end

local function spellKey(name, rank)
    return name .. "\031" .. rank
end

function Reader.money(platform)
    local money = platform:read(platform.api.GetMoney)
    return addon.isInteger(money, 0, maximumMoney) and money or nil
end

function Reader.spells(platform)
    local api = platform.api
    local book, enum = api.C_SpellBook, api.Enum
    local bank = enum and enum.SpellBookSpellBank and enum.SpellBookSpellBank.Player
    local kind = enum and enum.SpellBookItemType and enum.SpellBookItemType.Spell
    if not book or bank == nil or kind == nil then
        return nil
    end
    local lines = platform:read(book.GetNumSpellBookSkillLines)
    if not addon.isInteger(lines, 1, 40) then
        return nil
    end
    local rows, seen, count = {}, {}, 0
    for index = 1, lines do
        local line = platform:read(book.GetSpellBookSkillLineInfo, index)
        if type(line) ~= "table" then
            return nil
        end
        local offset, length = platform:plain(line.itemIndexOffset), platform:plain(line.numSpellBookItems)
        if not addon.isInteger(offset, 0, limit) or not addon.isInteger(length, 0, limit - offset) then
            return nil
        end
        count = count + length
        if count > limit then
            return nil
        end
        if platform:plain(line.isGuild) ~= true and platform:plain(line.shouldHide) ~= true then
            for slot = offset + 1, offset + length do
                local info = platform:read(book.GetSpellBookItemInfo, slot, bank)
                if type(info) ~= "table" then
                    return nil
                end
                local id, name = platform:plain(info.spellID), platform:plain(info.name)
                if platform:plain(info.itemType) == kind and platform:plain(info.isOffSpec) ~= true then
                    if not addon.isInteger(id, 1, 4294967295) or not addon.Profile.validText(name, 160) then
                        return nil
                    end
                    local rank = rankText(platform, info.subName)
                    local key = spellKey(name, rank)
                    if not seen[key] then
                        seen[key] = true
                        local icon = platform:plain(info.iconID)
                        local base = platform:plain(info.actionID)
                        rows[#rows + 1] = {
                            id = id,
                            base = addon.Profile.id(base),
                            name = name,
                            rank = rank,
                            icon = addon.isInteger(icon, 1, 4294967295) and icon or nil,
                        }
                    end
                end
            end
        end
    end
    return #rows > 0 and rows or nil
end

local function trainerRow(platform, index, level)
    local api = platform.api
    local ok, name, state, icon, required, subtext = pcall(api.GetTrainerServiceInfo, index)
    if not ok then
        return nil
    end
    name, state, icon = platform:plain(name), platform:plain(state), platform:plain(icon)
    required = platform:plain(required)
    if
        not addon.Profile.validText(name, 160)
        or (state ~= "used" and state ~= "available" and state ~= "unavailable")
    then
        return nil
    end
    if
        state == "used"
        or (required ~= nil and not addon.isInteger(required, 0, level))
        or (state == "unavailable" and required == nil)
    then
        return nil, true
    end
    local costOK, cost, profession = pcall(api.GetTrainerServiceCost, index)
    cost, profession = platform:plain(cost), platform:plain(profession)
    if profession == true then
        return nil, true
    end
    return {
        name = name,
        rank = rankText(platform, subtext),
        icon = addon.isInteger(icon, 1, 4294967295) and icon or nil,
        minimum = required,
        cost = costOK and addon.isInteger(cost, 0, maximumMoney) and cost or nil,
        blocked = state == "unavailable",
    },
        true
end

function Reader.trainer(platform, observedAt)
    local api = platform.api
    local typeInfo = api.Enum and api.Enum.TrainerType
    local provider = api.C_Trainer
    if
        not provider
        or not typeInfo
        or typeInfo.General == nil
        or platform:read(provider.GetTrainerType) ~= typeInfo.General
    then
        return nil
    end
    local level = platform:read(api.UnitLevel, "player")
    local count = platform:read(api.GetNumTrainerServices)
    if
        not addon.isInteger(level, 1, 255)
        or not addon.isInteger(count, 1, limit)
        or type(api.GetTrainerServiceInfo) ~= "function"
        or type(api.GetTrainerServiceCost) ~= "function"
        or platform:read(api.GetTrainerServiceTypeFilter, "available") == false
    then
        return nil
    end
    local entries, seen = {}, {}
    for index = 1, count do
        local row, readable = trainerRow(platform, index, level)
        if not readable then
            return nil
        end
        if row then
            local key = spellKey(row.name, row.rank)
            if not seen[key] then
                entries[#entries + 1], seen[key] = row, true
            end
        end
    end
    return { entries = entries, level = level, observedAt = observedAt }
end

-- What an open profession trainer asks for the guided routes' recipes, as
-- { [spell] = copper }, and for the ranks it lists and the player has not
-- learned, as { { skill, cap, cost, available } }: the client tells it only
-- while the window is open. Nil at any other trainer; recipes are nil when
-- none is listed.
function Reader.recipeCosts(platform)
    local api = platform.api
    local kinds, provider = api.Enum and api.Enum.TrainerType, api.C_Trainer
    local kind = provider and platform:read(provider.GetTrainerType)
    if not kinds or kinds.Tradeskills == nil or kind ~= kinds.Tradeskills then
        return nil
    end
    local count = platform:read(api.GetNumTrainerServices)
    if
        not addon.isInteger(count, 1, limit)
        or type(api.GetTrainerServiceInfo) ~= "function"
        or type(api.GetTrainerServiceCost) ~= "function"
    then
        return nil
    end
    local wanted = addon.RewardRecipeMaterials.trainerRecipes(platform)
    local services = addon.ProfessionCosts.rankServices()
    local costs, ranks = nil, {}
    for index = 1, count do
        local ok, name, state = pcall(api.GetTrainerServiceInfo, index)
        name, state = ok and platform:plain(name), ok and platform:plain(state)
        local spell = type(name) == "string" and wanted[name]
        local rank = type(name) == "string" and services[name]
        local cost = (spell or rank) and platform:read(api.GetTrainerServiceCost, index)
        cost = addon.isInteger(cost, 1, maximumMoney) and cost or nil
        if spell and cost then
            costs = costs or {}
            costs[spell] = cost
        elseif rank and state ~= "used" then
            ranks[#ranks + 1] =
                { skill = rank.skill, cap = rank.cap, cost = cost, available = state == "available" }
        end
    end
    return costs, ranks
end

function Reader.missing(trainer, spells)
    local known, rows, total, unpriced = {}, {}, 0, false
    for _, row in ipairs(spells or {}) do
        known[spellKey(row.name, row.rank)] = true
    end
    for _, row in ipairs(trainer and trainer.entries or {}) do
        if not known[spellKey(row.name, row.rank)] then
            rows[#rows + 1] = row
            if not row.blocked then
                if row.cost and row.cost <= maximumMoney - total then
                    total = total + row.cost
                else
                    unpriced = true
                end
            end
        end
    end
    return rows, total, unpriced
end

local function knownRank(ids, known)
    for _, id in ipairs(ids) do
        if known[id] then
            return true
        end
    end
    return false
end

function Reader.estimate(class, level, spells)
    local catalogue = Data[class]
    if not catalogue or not addon.isInteger(level, 1, 255) or not spells then
        return nil
    end
    local learned, names, highest = {}, {}, {}
    for _, spell in ipairs(spells) do
        learned[spell.id] = true
        if spell.name then
            names[spell.name] = true
        end
        if spell.base then
            learned[spell.base] = true
        end
    end
    for _, row in ipairs(catalogue) do
        local family, rank, ids = row[1], row[2], row[5]
        if rank > 0 and knownRank(ids, learned) then
            highest[family] = math.max(highest[family] or 0, rank)
        end
    end
    -- Trainers teach the later ranks of a talent only to who has it.
    local talents = addon.TrainingTalents[class]
    local function untrained(name)
        local talent = talents[name]
        return talent and not learned[talent] and not names[name] and not highest[name]
    end
    local entries, total = {}, 0
    for _, row in ipairs(catalogue) do
        local name, rank, minimum, price, ids = unpack(row)
        if minimum > level then
            break
        end
        local missing = (rank == 0 or rank > (highest[name] or 0)) and not knownRank(ids, learned)
        if missing and not untrained(name) then
            entries[#entries + 1] =
                { name = name, rankNumber = rank, minimum = minimum, cost = price, spell = ids[1] }
            total = total + price
        end
    end
    return entries, total
end
