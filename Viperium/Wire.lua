local _, addon = ...
local Wire = { protocol = 1, maxBytes = 224 }
addon.Wire = Wire

local header = string.format("%d|%d|", Wire.protocol, addon.Store.schema)
local guildKinds = { H = true, O = true, P = true }
local whisperKinds = { R = true, D = true, A = true, W = true }
-- DATA and WELCOME may carry the sender's own policy record.
local payloadKinds = { D = true, W = true }
local empty = "-"

local function split(message, separator)
    local fields = {}
    for field in (message .. separator):gmatch("([^" .. separator .. "]*)" .. separator) do
        fields[#fields + 1] = field
    end
    return fields
end

local function decimal(value)
    if #value > 10 or not value:match("^[1-9]%d*$") then
        return nil
    end
    local number = tonumber(value)
    if addon.isInteger(number, 1, 4294967295) then
        return number
    end
end

function Wire.unpackPolicy(raw)
    if type(raw) ~= "string" or #raw > Wire.maxBytes or raw:find("[^!-~]") then
        return nil
    end
    local fields = split(raw, "|")
    local kind = fields[1]
    if (kind ~= "A" and kind ~= "M" and kind ~= "V") or #fields ~= 6 then
        return nil
    end
    -- Administrator records (A) may extend a capability to Novizio (6). Legacy
    -- leader (M) and deputy (V) records keep the 2.14 range.
    local digit = kind == "A" and "[0-6]" or "[0-5]"
    local revision, at = decimal(fields[2]), decimal(fields[3])
    if not revision or not at or not fields[6]:match("^" .. digit:rep(6) .. "$") then
        return nil
    end
    local operation = { kind = kind, revision = revision, at = at, caps = fields[6], raw = raw }
    if kind == "V" then
        if not addon.isGUID(fields[4]) or not addon.isHex(fields[5], 16) then
            return nil
        end
        operation.parentActor, operation.parent = fields[4], fields[5]
        return operation
    end
    if fields[4] ~= empty then
        if kind == "A" or not addon.isGUID(fields[4]) then
            return nil
        end
        operation.delegate = fields[4]
    end
    local ranks = split(fields[5], ",")
    if #ranks ~= 5 then
        return nil
    end
    local seen = {}
    for _, key in ipairs(ranks) do
        if key ~= empty then
            if not addon.isHex(key, 16) or seen[key] then
                return nil
            end
            seen[key] = true
        end
    end
    operation.ranks = ranks
    return operation
end

function Wire.packPolicy(operation)
    local fourth, fifth
    if operation.kind == "A" then
        fourth, fifth = empty, table.concat(operation.ranks, ",")
    elseif operation.kind == "M" then
        fourth, fifth = operation.delegate or empty, table.concat(operation.ranks, ",")
    else
        fourth, fifth = operation.parentActor, operation.parent
    end
    local raw = string.format(
        "%s|%d|%d|%s|%s|%s",
        operation.kind,
        operation.revision,
        operation.at,
        fourth,
        fifth,
        operation.caps
    )
    return Wire.unpackPolicy(raw)
end

function Wire.encode(kind, nonce, policy)
    if kind == "P" then
        return header .. kind .. "|" .. policy
    end
    return header .. kind .. "|" .. nonce .. (policy and "|" .. policy or "")
end

function Wire.decode(message, channel)
    if type(message) ~= "string" or #message > Wire.maxBytes or message:find("[^!-~]") then
        return nil, "invalid"
    end
    local version, schema, kind, body = message:match("^(%d+)|(%d+)|([A-Z])|(.+)$")
    if not ((channel == "GUILD" and guildKinds[kind]) or (channel == "WHISPER" and whisperKinds[kind])) then
        return nil, "invalid"
    end
    if version .. "|" .. schema .. "|" ~= header then
        return nil, "incompatible"
    end
    if kind == "P" then
        local operation = Wire.unpackPolicy(body)
        if operation then
            return kind, nil, operation
        end
        return nil, "invalid"
    end
    local nonce, payload = body:match("^([^|]+)|(.+)$")
    nonce = nonce or body
    if not addon.isHex(nonce, 16) or (payload and not payloadKinds[kind]) then
        return nil, "invalid"
    end
    if payload then
        local operation = Wire.unpackPolicy(payload)
        if not operation then
            return nil, "invalid"
        end
        return kind, nonce, operation
    end
    return kind, nonce
end
