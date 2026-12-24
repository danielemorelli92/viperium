local _, addon = ...
local Wire = addon.Wire
local Records = { partSize = 180, maxParts = 8 }
addon.RecordWire = Records

function Records.number(text)
    return text and #text <= 10 and text:match("^%d+$") and tonumber(text) or nil
end

function Records.escape(text)
    return (text:gsub("[%%|\127-\255]", function(byte)
        return ("%%%02X"):format(byte:byte())
    end))
end

function Records.unescape(text)
    if text:gsub("%%%x%x", ""):find("%%") then
        return nil
    end
    return (text:gsub("%%(%x%x)", function(hex)
        return string.char(tonumber(hex, 16))
    end))
end

--- Text written by another client. The game reads `|` and a letter as a
--- texture, a color or a link, so received text never keeps such a mark.
function Records.clean(text)
    return text and text:find("|", 1, true) and (text:gsub("|+(%w)", "%1")) or text
end

function Records.frames(body, maxParts)
    local total = math.ceil(#body / Records.partSize)
    if total > (maxParts or Records.maxParts) then
        return nil
    end
    local digest = addon.sha256(body):sub(1, 16)
    local result = {}
    for index = 1, total do
        result[index] = ("D|%s|%d|%d|%s"):format(
            digest,
            index,
            total,
            body:sub((index - 1) * Records.partSize + 1, index * Records.partSize)
        )
    end
    return result
end

function Records.packet(message)
    return type(message) == "string" and #message <= Wire.maxBytes and not message:find("[^ -~]")
end

function Records.fragment(message, maxParts)
    local digest, index, total, part = message:match("^D|([0-9a-f]+)|(%d%d?)|(%d%d?)|(.+)$")
    index, total = tonumber(index), tonumber(total)
    if
        addon.isHex(digest, 16)
        and addon.isInteger(total, 1, maxParts or Records.maxParts)
        and addon.isInteger(index, 1, total)
        and #part <= Records.partSize
    then
        return digest, index, total, part
    end
end
