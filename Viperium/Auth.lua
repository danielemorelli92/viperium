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

-- Seconds of continuous native absence before departure is accepted. A
-- character already seen in a guild this session left or was removed. At login,
-- the client can report no guild while clubs are still loading, so the window is
-- longer and shorter only after the native club list is known to be loaded.
Auth.absenceAfterMembership = 5
Auth.absenceAfterClubsLoaded = 30
Auth.absenceAtLogin = 120

function Auth.absenceWindow(memberSeen, clubsLoaded)
    if memberSeen then
        return Auth.absenceAfterMembership
    elseif clubsLoaded then
        return Auth.absenceAfterClubsLoaded
    end
    return Auth.absenceAtLogin
end

function Auth.evaluate(identity, expected, now, absenceSince, window)
    if identity.kind == "absent" then
        absenceSince = absenceSince or now
        if now - absenceSince >= (window or Auth.absenceAfterMembership) then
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
