local _, addon = ...
local Auth = {}
addon.Auth = Auth

function Auth.nameDigest(name)
    if type(name) ~= "string" or #name > 128 then
        return nil
    end
    name = addon.asciiLower(addon.trim(name))
    if name == "" then
        return nil
    end
    return addon.sha256(name)
end

function Auth.evaluate(identity, expected, now, absenceSince)
    if identity.kind == "absent" then
        absenceSince = absenceSince or now
        if now - absenceSince >= 5 then
            return "denied", "noGuild", absenceSince
        end
        return "unknown", "checking", absenceSince
    end
    if identity.kind ~= "guild" then
        return "unknown", identity.reason or "checking"
    end
    if not addon.isHex(expected, 64) then
        return "unknown", "needsHash"
    end
    if not identity.digest then
        return "unknown", "hashUnavailable"
    end
    if identity.digest ~= expected then
        return "denied", "hashMismatch"
    end
    return "authorized", "authorized"
end
