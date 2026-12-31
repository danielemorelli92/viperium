local _, addon = ...
-- The invites to the guild's Discord server and Telegram group. Only the part
-- after the site travels and is saved, so a member can never receive an
-- address outside discord.gg and t.me.
local Links = {}
addon.GuildLinks = Links

Links.order = { "D", "T" }
-- What the administrator says to the guild: the invites, and "R", whether all
-- the loot of a raid can be reserved ("all") or only some kinds ("own").
Links.shared = { "D", "T", "R" }

-- The invites every member has from the start (the owner accepts that they are
-- public, 2026-12-25). One the administrator saves in the game replaces them.
Links.defaults = { D = "VX5sS44C2j", T = "+sgcT0CkV62EwMjNk" }

local sites = {
    D = {
        base = "https://discord.gg/",
        prefixes = {
            "discord.gg/",
            "discord.com/invite/",
            "discordapp.com/invite/",
        },
    },
    T = {
        base = "https://t.me/",
        prefixes = { "t.me/", "telegram.me/", "telegram.dog/" },
    },
}

--- Whether `code` is the invite of a channel, as sent between members.
function Links.valid(channel, code)
    if type(code) ~= "string" or #code > 64 then
        return false
    elseif channel == "D" then
        return #code >= 2 and code:match("^%w[%w%-]*$") ~= nil
    elseif channel == "T" then
        -- A private invite, or the public name of a group or channel.
        return (#code >= 11 and code:match("^%+[%w_%-]+$") ~= nil)
            or (#code >= 5 and #code <= 32 and code:match("^%a[%w_]*$") ~= nil)
    elseif channel == "R" then
        return code == "all" or code == "own"
    end
    return false
end

--- The invite in a pasted address, or nil when it is not one of the channel.
function Links.parse(channel, text)
    local site = sites[channel]
    text = site and type(text) == "string" and addon.trim(text)
    if not text or #text > 200 then
        return nil
    end
    text = text:gsub("^[Hh][Tt][Tt][Pp][Ss]?://", ""):gsub("^[Ww][Ww][Ww]%.", "")
    local lower = addon.asciiLower(text)
    for _, prefix in ipairs(site.prefixes) do
        if lower:sub(1, #prefix) == prefix then
            local code = text:sub(#prefix + 1):gsub("[?#].*$", ""):gsub("/$", "")
            if channel == "T" then
                code = code:gsub("^joinchat/", "+")
            end
            return Links.valid(channel, code) and code or nil
        end
    end
end

function Links.url(channel, code)
    return sites[channel] and Links.valid(channel, code) and sites[channel].base .. code or nil
end
