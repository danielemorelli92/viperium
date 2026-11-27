local _, addon = ...

addon.version = "0.1.0-alpha.4"
addon.configuredGuildHash = "e4e356b9c2798e34cbd6305e07708315270b4e4336194bf9ade2f56bc4955ac6"
addon.project = 18 -- Camelot (Forever)
addon.prefix = "VIPERIUM"

function addon.isInteger(value, minimum, maximum)
    return type(value) == "number" and value >= minimum and value <= maximum and value % 1 == 0
end

function addon.isGUID(value)
    return type(value) == "string" and #value <= 32 and value:match("^Player%-%d+%-%x+$") ~= nil
end

function addon.isHex(value, length)
    return type(value) == "string" and #value == length and value:match("^[0-9a-f]+$") ~= nil
end

function addon.trim(value)
    return (value:gsub("^[ \t\r\n]+", ""):gsub("[ \t\r\n]+$", ""))
end

function addon.asciiLower(value)
    return (value:gsub("[A-Z]", function(letter)
        return string.char(letter:byte() + 32)
    end))
end
