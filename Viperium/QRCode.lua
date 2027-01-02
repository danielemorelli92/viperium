local _, addon = ...

-- An address as a square to frame with the phone, for who cannot copy it: the
-- game opens no address and writes no clipboard. Only what an invite needs of
-- ISO/IEC 18004: bytes, one block, 29 or 33 modules a side.
local Code = {}
addon.QRCode = Code

-- The versions used, from the strongest correction: the modules, the bytes of
-- data, those of correction, the level as the format writes it (L 1, M 0) and
-- where the small square stands.
local versions = {
    { size = 29, data = 44, more = 26, level = 0, mark = 22 },
    { size = 29, data = 55, more = 15, level = 1, mark = 22 },
    { size = 33, data = 80, more = 20, level = 1, mark = 26 },
}

local function xor(a, b)
    local result, unit = 0, 1
    while a > 0 or b > 0 do
        if a % 2 ~= b % 2 then
            result = result + unit
        end
        a, b, unit = math.floor(a / 2), math.floor(b / 2), unit * 2
    end
    return result
end

-- The powers of 2 in the field of 256 with the polynomial 285.
local power, log
local function field()
    if power then
        return
    end
    power, log = {}, {}
    local value = 1
    for exponent = 0, 254 do
        power[exponent], log[value] = value, exponent
        value = value * 2
        if value > 255 then
            value = xor(value, 285)
        end
    end
end

local function times(a, b)
    if a == 0 or b == 0 then
        return 0
    end
    return power[(log[a] + log[b]) % 255]
end

-- The bytes of correction of `data`: the rest of a division.
local function correction(data, count)
    local divisor = { 1 }
    for index = 0, count - 1 do
        local next = {}
        for place = 1, #divisor + 1 do
            local own, before = divisor[place] or 0, divisor[place - 1] or 0
            next[place] = xor(own, times(before, power[index]))
        end
        divisor = next
    end
    local rest = {}
    for index = 1, count do
        rest[index] = 0
    end
    for _, byte in ipairs(data) do
        local factor = xor(byte, table.remove(rest, 1))
        rest[count] = 0
        for index = 1, count do
            if factor ~= 0 then
                rest[index] = xor(rest[index], times(divisor[index + 1], factor))
            end
        end
    end
    return rest
end

-- The bits to draw: mode, length, text, filling, correction.
local function bitsOf(text, version)
    local bits = {}
    local function put(value, width)
        for place = width - 1, 0, -1 do
            bits[#bits + 1] = math.floor(value / 2 ^ place) % 2
        end
    end
    put(4, 4)
    put(#text, 8)
    for index = 1, #text do
        put(text:byte(index), 8)
    end
    put(0, 4)
    local data, filling = {}, { 236, 17 }
    for index = 1, #bits, 8 do
        local byte = 0
        for place = 0, 7 do
            byte = byte * 2 + (bits[index + place] or 0)
        end
        data[#data + 1] = byte
    end
    for index = 1, version.data - #data do
        data[#data + 1] = filling[(index - 1) % 2 + 1]
    end
    local more = correction(data, version.more)
    bits = {}
    for _, list in ipairs({ data, more }) do
        for _, byte in ipairs(list) do
            put(byte, 8)
        end
    end
    return bits
end

local masks = {
    function(x, y)
        return (x + y) % 2 == 0
    end,
    function(_, y)
        return y % 2 == 0
    end,
    function(x)
        return x % 3 == 0
    end,
    function(x, y)
        return (x + y) % 3 == 0
    end,
    function(x, y)
        return (math.floor(y / 2) + math.floor(x / 3)) % 2 == 0
    end,
    function(x, y)
        return x * y % 2 + x * y % 3 == 0
    end,
    function(x, y)
        return (x * y % 2 + x * y % 3) % 2 == 0
    end,
    function(x, y)
        return ((x + y) % 2 + x * y % 3) % 2 == 0
    end,
}

-- What does not carry the text: the three large squares, the small one, the
-- dotted lines and the room of the format. Rows and columns count from 0.
local function frameOf(version)
    local size, rows = version.size, {}
    for y = 0, size - 1 do
        rows[y] = {}
    end
    local function square(left, top, width, draw)
        for y = top, top + width - 1 do
            for x = left, left + width - 1 do
                if rows[y] and x >= 0 and x < size then
                    local far =
                        math.max(math.abs(x - left - (width - 1) / 2), math.abs(y - top - (width - 1) / 2))
                    rows[y][x] = draw(far)
                end
            end
        end
    end
    local function large(far)
        return far ~= 2 and far ~= 4
    end
    for _, corner in ipairs({ { -1, -1 }, { size - 8, -1 }, { -1, size - 8 } }) do
        square(corner[1], corner[2], 9, large)
    end
    square(version.mark - 2, version.mark - 2, 5, function(far)
        return far ~= 1
    end)
    for at = 8, size - 9 do
        rows[6][at], rows[at][6] = at % 2 == 0, at % 2 == 0
    end
    return rows
end

-- The level and the mask, twice, each bit at { column, row }.
local function places(size)
    local first, second = {}, {}
    for index = 0, 14 do
        if index < 6 then
            first[index] = { 8, index }
        elseif index < 8 then
            first[index] = { 8, index + 1 }
        elseif index == 8 then
            first[index] = { 7, 8 }
        else
            first[index] = { 14 - index, 8 }
        end
        second[index] = index < 8 and { size - 1 - index, 8 } or { 8, size - 15 + index }
    end
    return first, second
end

local function format(rows, version, mask)
    local value = version.level * 8 + mask
    local rest = value
    for _ = 1, 10 do
        rest = rest * 2
        if rest >= 1024 then
            rest = xor(rest, 1335)
        end
    end
    local whole = xor(value * 1024 + rest, 21522)
    local first, second = places(version.size)
    for index = 0, 14 do
        local dark = math.floor(whole / 2 ^ index) % 2 == 1
        rows[first[index][2]][first[index][1]] = dark
        rows[second[index][2]][second[index][1]] = dark
    end
    rows[version.size - 8][8] = true
end

-- The text goes up and down in pairs of columns from the right.
local function draw(version, bits, mask)
    local rows, size, at = frameOf(version), version.size, 0
    format(rows, version, mask)
    local up, right = true, size - 1
    while right > 0 do
        if right == 6 then
            right = 5
        end
        for step = 0, size - 1 do
            local y = up and size - 1 - step or step
            for x = right, right - 1, -1 do
                if rows[y][x] == nil then
                    at = at + 1
                    rows[y][x] = (bits[at] == 1) ~= masks[mask + 1](x, y)
                end
            end
        end
        up, right = not up, right - 2
    end
    return rows
end

-- Long lines of one color and full squares are hard to read: fewer is better.
local function cost(rows, size)
    local sum = 0
    for a = 0, size - 1 do
        for turned = 1, 2 do
            local run, last = 0, nil
            for b = 0, size - 1 do
                local dark = turned == 1 and rows[a][b] or turned == 2 and rows[b][a]
                run = dark == last and run + 1 or 1
                last = dark
                sum = sum + (run == 5 and 3 or run > 5 and 1 or 0)
                if turned == 1 and a > 0 and b > 0 then
                    local same = rows[a - 1][b] == dark and rows[a][b - 1] == dark
                    sum = sum + (same and rows[a - 1][b - 1] == dark and 3 or 0)
                end
            end
        end
    end
    return sum
end

--- The square of a text: rows from 0 of columns from 0, true where it is dark,
--- and how many modules a side. Nil for a text too long.
function Code.make(text)
    field()
    for _, version in ipairs(versions) do
        if #text + 2 <= version.data then
            local bits, best, least = bitsOf(text, version), nil, nil
            for mask = 0, 7 do
                local rows = draw(version, bits, mask)
                local value = cost(rows, version.size)
                if not least or value < least then
                    best, least = rows, value
                end
            end
            return best, version.size
        end
    end
end
