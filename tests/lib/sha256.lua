-- SHA-256 (FIPS 180-4) for the specs, so they can pin an embedded library's files without a tool or a
-- dependency. Test-only: it needs LuaJIT's bit library. Sha256(text) returns the digest in lower-case hex.
local bit = require("bit")
local band, bnot, bxor, ror, rshift = bit.band, bit.bnot, bit.bxor, bit.ror, bit.rshift

-- The first 32 bits of the fractional part of x. A double holds enough of them for these small roots.
local function fraction(x)
    return bit.tobit(math.floor((x - math.floor(x)) * 2 ^ 32))
end

-- The round constants come from the cube roots of the first 64 primes, the start values from the square
-- roots of the first 8.
local K, START = {}, {}
local n = 2
while #K < 64 do
    local prime = true
    for d = 2, math.floor(math.sqrt(n)) do
        prime = prime and n % d ~= 0
    end
    if prime then
        K[#K + 1] = fraction(n ^ (1 / 3))
        if #START < 8 then
            START[#START + 1] = fraction(math.sqrt(n))
        end
    end
    n = n + 1
end

local function word(value)
    return string.char(
        band(rshift(value, 24), 255),
        band(rshift(value, 16), 255),
        band(rshift(value, 8), 255),
        band(value, 255)
    )
end

return function(text)
    local length = #text
    text = text
        .. "\128"
        .. string.rep("\0", (55 - length) % 64)
        .. word(math.floor(length / 2 ^ 29))
        .. word(length * 8)
    local h = { unpack(START) }
    local w = {}
    for at = 1, #text, 64 do
        for i = 1, 16 do
            local a, b, c, d = string.byte(text, at + i * 4 - 4, at + i * 4 - 1)
            w[i] = bit.tobit(a * 2 ^ 24 + b * 2 ^ 16 + c * 2 ^ 8 + d)
        end
        for i = 17, 64 do
            local x, y = w[i - 15], w[i - 2]
            local s0 = bxor(ror(x, 7), ror(x, 18), rshift(x, 3))
            local s1 = bxor(ror(y, 17), ror(y, 19), rshift(y, 10))
            w[i] = bit.tobit(w[i - 16] + s0 + w[i - 7] + s1)
        end
        local a, b, c, d, e, f, g, last = unpack(h)
        for i = 1, 64 do
            local s1 = bxor(ror(e, 6), ror(e, 11), ror(e, 25))
            local t1 = last + s1 + bxor(band(e, f), band(bnot(e), g)) + K[i] + w[i]
            local s0 = bxor(ror(a, 2), ror(a, 13), ror(a, 22))
            local t2 = s0 + bxor(band(a, b), band(a, c), band(b, c))
            last, g, f, e, d, c, b, a = g, f, e, bit.tobit(d + t1), c, b, a, bit.tobit(t1 + t2)
        end
        for i, value in ipairs({ a, b, c, d, e, f, g, last }) do
            h[i] = bit.tobit(h[i] + value)
        end
    end
    local out = {}
    for i = 1, 8 do
        out[i] = bit.tohex(h[i])
    end
    return table.concat(out)
end
