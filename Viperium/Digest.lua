local _, addon = ...
local nativeBit = bit
local MOD32 = 4294967296

-- SHA-256 compression and padding, specified by FIPS 180-4 sections 5 and 6.
-- The Forever bit API is also used by the standalone Lua 5.1 test runner.
local constants = {
    0x428a2f98,
    0x71374491,
    0xb5c0fbcf,
    0xe9b5dba5,
    0x3956c25b,
    0x59f111f1,
    0x923f82a4,
    0xab1c5ed5,
    0xd807aa98,
    0x12835b01,
    0x243185be,
    0x550c7dc3,
    0x72be5d74,
    0x80deb1fe,
    0x9bdc06a7,
    0xc19bf174,
    0xe49b69c1,
    0xefbe4786,
    0x0fc19dc6,
    0x240ca1cc,
    0x2de92c6f,
    0x4a7484aa,
    0x5cb0a9dc,
    0x76f988da,
    0x983e5152,
    0xa831c66d,
    0xb00327c8,
    0xbf597fc7,
    0xc6e00bf3,
    0xd5a79147,
    0x06ca6351,
    0x14292967,
    0x27b70a85,
    0x2e1b2138,
    0x4d2c6dfc,
    0x53380d13,
    0x650a7354,
    0x766a0abb,
    0x81c2c92e,
    0x92722c85,
    0xa2bfe8a1,
    0xa81a664b,
    0xc24b8b70,
    0xc76c51a3,
    0xd192e819,
    0xd6990624,
    0xf40e3585,
    0x106aa070,
    0x19a4c116,
    0x1e376c08,
    0x2748774c,
    0x34b0bcb5,
    0x391c0cb3,
    0x4ed8aa4a,
    0x5b9cca4f,
    0x682e6ff3,
    0x748f82ee,
    0x78a5636f,
    0x84c87814,
    0x8cc70208,
    0x90befffa,
    0xa4506ceb,
    0xbef9a3f7,
    0xc67178f2,
}

function addon.digestAvailable()
    return type(nativeBit) == "table"
        and type(nativeBit.band) == "function"
        and type(nativeBit.bxor) == "function"
        and type(nativeBit.bnot) == "function"
        and type(nativeBit.bor) == "function"
        and type(nativeBit.rshift) == "function"
        and type(nativeBit.lshift) == "function"
end

local function rotate(value, count)
    return nativeBit.bor(nativeBit.rshift(value, count), nativeBit.lshift(value, 32 - count))
end

local function xor3(a, b, c)
    return nativeBit.bxor(nativeBit.bxor(a, b), c)
end

local function wordBytes(value)
    return string.char(
        math.floor(value / 16777216) % 256,
        math.floor(value / 65536) % 256,
        math.floor(value / 256) % 256,
        value % 256
    )
end

function addon.sha256(message)
    if not addon.digestAvailable() then
        return nil
    end
    local bits = #message * 8
    message = message
        .. "\128"
        .. string.rep("\0", (55 - #message) % 64)
        .. wordBytes(math.floor(bits / MOD32))
        .. wordBytes(bits)
    local state =
        { 0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19 }
    local words = {}
    local band, bxor, bnot, rshift = nativeBit.band, nativeBit.bxor, nativeBit.bnot, nativeBit.rshift
    for offset = 1, #message, 64 do
        for i = 1, 16 do
            local a, b, c, d = message:byte(offset + (i - 1) * 4, offset + (i - 1) * 4 + 3)
            words[i] = ((a * 256 + b) * 256 + c) * 256 + d
        end
        for i = 17, 64 do
            local x, y = words[i - 15], words[i - 2]
            local s0 = xor3(rotate(x, 7), rotate(x, 18), rshift(x, 3))
            local s1 = xor3(rotate(y, 17), rotate(y, 19), rshift(y, 10))
            words[i] = (words[i - 16] + s0 + words[i - 7] + s1) % MOD32
        end
        local a, b, c, d, e, f, g, h = unpack(state)
        for i = 1, 64 do
            local s1 = xor3(rotate(e, 6), rotate(e, 11), rotate(e, 25))
            local choose = bxor(band(e, f), band(bnot(e), g))
            local t1 = (h + s1 + choose + constants[i] + words[i]) % MOD32
            local s0 = xor3(rotate(a, 2), rotate(a, 13), rotate(a, 22))
            local majority = xor3(band(a, b), band(a, c), band(b, c))
            h, g, f, e, d, c, b, a = g, f, e, (d + t1) % MOD32, c, b, a, (t1 + s0 + majority) % MOD32
        end
        local result = { a, b, c, d, e, f, g, h }
        for i = 1, 8 do
            state[i] = (state[i] + result[i]) % MOD32
        end
    end
    for i = 1, 8 do
        state[i] = string.format("%08x", state[i])
    end
    return table.concat(state)
end
