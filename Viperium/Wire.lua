local _, addon = ...
local Wire = { protocol = 1, maxBytes = 224 }
addon.Wire = Wire

local header = string.format("%d|%d|", Wire.protocol, addon.Store.schema)
-- HELLO announces a session, a beacon answers several newcomers at once and P
-- broadcasts the administrator's policy. A WELCOME whisper answers one HELLO
-- and may carry the administrator's policy record.
local guildKinds = { H = true, B = true, P = true }
local whisperKinds = { W = true }
local payloadKinds = { W = true }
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

-- The administrator's policy record: `A|revision|at|-|ranks|caps`. Each caps
-- digit is the lowest role (1-6) holding a capability, 0 disables it.
function Wire.unpackPolicy(raw)
    if type(raw) ~= "string" or #raw > Wire.maxBytes or raw:find("[^!-~]") then
        return nil
    end
    local fields = split(raw, "|")
    if fields[1] ~= "A" or #fields ~= 6 or fields[4] ~= empty then
        return nil
    end
    local revision, at = decimal(fields[2]), decimal(fields[3])
    if not revision or not at or not fields[6]:match("^" .. ("[0-6]"):rep(6) .. "$") then
        return nil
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
    return { kind = "A", revision = revision, at = at, ranks = ranks, caps = fields[6], raw = raw }
end

function Wire.packPolicy(operation)
    if operation.kind ~= "A" then
        return nil
    end
    local raw = string.format(
        "A|%d|%d|%s|%s|%s",
        operation.revision,
        operation.at,
        empty,
        table.concat(operation.ranks, ","),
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
