local _, addon = ...
local Model = {}
addon.RecipeExchangeModel = Model

local DAY = 86400
local durations = { [0] = true, [7] = true, [14] = true, [30] = true, [60] = true, [90] = true }
Model.day = DAY
Model.limit = 128
Model.hintLifetime = 300
Model.maxAge = 7 * DAY

function Model.duration(days)
    return durations[days] == true
end

function Model.active(record, at)
    return record and record.state == "open" and (record.expires == 0 or record.expires > at)
end

function Model.key(kind, spell)
    return kind .. ":" .. tostring(spell)
end

local kinds = { W = true, O = true }
local states = { open = true, cancelled = true, acquired = true, learned = true }

function Model.decode(message, at)
    if type(message) ~= "string" or #message > 128 then
        return nil
    end
    local kind, state, item, spell, profession, revision, changed, expires =
        message:match("^D|([WO])|([a-z]+)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)$")
    item, spell, profession = tonumber(item), tonumber(spell), tonumber(profession)
    revision, changed, expires = tonumber(revision), tonumber(changed), tonumber(expires)
    if
        not kinds[kind]
        or not states[state]
        or not addon.Profile.id(item)
        or not addon.Profile.id(spell)
        or not addon.Profile.id(profession)
        or not addon.isInteger(revision, 1, 4294967295)
        or not addon.isInteger(changed, 1, at + 120)
        or not addon.isInteger(expires, 0, math.min(4294967295, changed + 90 * DAY))
        or (kind == "O" and (expires == 0 or (state ~= "open" and state ~= "cancelled")))
        or (state == "open" and not Model.duration(expires == 0 and 0 or (expires - changed) / DAY))
    then
        return nil
    end
    return {
        kind = kind,
        state = state,
        item = item,
        spell = spell,
        profession = profession,
        revision = revision,
        changed = changed,
        expires = expires,
    }
end

function Model.encode(record)
    if record.kind == "F" then
        return ("F|%d|%d|%d|%d"):format(record.item, record.spell, record.profession, record.changed)
    end
    return ("D|%s|%s|%d|%d|%d|%d|%d|%d"):format(
        record.kind,
        record.state,
        record.item,
        record.spell,
        record.profession,
        record.revision,
        record.changed,
        record.expires
    )
end

function Model.decodeHint(message, at)
    if type(message) ~= "string" or #message > 64 then
        return nil
    end
    local item, spell, profession, changed = message:match("^F|(%d+)|(%d+)|(%d+)|(%d+)$")
    item, spell, profession, changed =
        tonumber(item), tonumber(spell), tonumber(profession), tonumber(changed)
    if
        addon.Profile.id(item)
        and addon.Profile.id(spell)
        and addon.Profile.id(profession)
        and addon.isInteger(changed, math.max(1, at - Model.hintLifetime), at + 30)
    then
        return { kind = "F", item = item, spell = spell, profession = profession, changed = changed }
    end
end

function Model.rank(recipe, candidates)
    local result = {}
    for _, candidate in ipairs(candidates) do
        if not candidate.excluded then
            local skill = candidate.rank
            local distance = skill and recipe.rank and math.abs(skill - recipe.rank)
            local verifiedSpec = candidate.specialization == true
            local fresh = candidate.fresh and distance and (not recipe.restricted or verifiedSpec)
            local band = fresh and distance <= 15
            local tier = 5
            if candidate.requested then
                tier = 1
            elseif fresh then
                tier = candidate.artisan and (band and 2 or 3) or 4
            end
            result[#result + 1] = {
                guid = candidate.guid,
                name = candidate.name,
                rank = skill,
                tier = tier,
                distance = (fresh and distance) or math.huge,
                ready = band and skill >= recipe.rank or false,
                uncertain = not fresh or not candidate.requested,
                evidence = candidate.missing and "recipeCandidateUnknown"
                    or (not candidate.fresh and "recipeCandidateStale")
                    or (recipe.restricted and not verifiedSpec and "recipeCandidateSpecialization")
                    or (not candidate.requested and "recipeUncertain" or nil),
            }
        end
    end
    table.sort(result, function(a, b)
        if a.tier ~= b.tier then
            return a.tier < b.tier
        end
        if a.tier == 2 and a.ready ~= b.ready then
            return a.ready
        end
        if a.distance ~= b.distance then
            return a.distance < b.distance
        end
        return a.guid < b.guid
    end)
    return result
end
