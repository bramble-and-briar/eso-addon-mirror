-- ==================================================================================================
-- Bit packing: unsigned integers of a given bit width packed into printable text, 6 bits per character,
-- least significant bits first. Each value takes only the bits it needs, so numeric data is about half
-- the size of decimal text. The alphabet is URL safe and has no "|" (ESO text markup).

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"

-- digit -> character and character -> digit
local CHARS = {}
local DIGITS = {}
for i = 1, #ALPHABET do
    local char = ALPHABET:sub(i, i)
    CHARS[i - 1] = char
    DIGITS[char] = i - 1
end

-- Lua numbers are exact integers up to 2^53, and the buffer holds up to 5 leftover bits plus the value
local MAX_BITS = 46

-- Writes values into a growing text; characters are produced as soon as 6 bits are available
local function NewBitWriter()
    local chars, buffer, bufferBits = {}, 0, 0
    local writer = {}

    function writer:Write(value, bits)
        assert(bits >= 1 and bits <= MAX_BITS, "bit width must be 1 to 46")
        assert(value >= 0 and value < 2 ^ bits and value % 1 == 0, "value does not fit in the bit width")

        buffer = buffer + value * 2 ^ bufferBits
        bufferBits = bufferBits + bits
        while bufferBits >= 6 do
            local digit = buffer % 64
            chars[#chars + 1] = CHARS[digit]
            buffer = (buffer - digit) / 64
            bufferBits = bufferBits - 6
        end
    end

    -- Flushes the last partial character and returns the text
    function writer:Finish()
        if bufferBits > 0 then
            chars[#chars + 1] = CHARS[buffer]
            buffer, bufferBits = 0, 0
        end
        return table.concat(chars)
    end

    return writer
end

-- Reads values back in the order and bit widths they were written. Read returns nil at the end of the text
-- or on a character outside the alphabet (damaged text)
local function NewBitReader(text)
    local pos, buffer, bufferBits = 1, 0, 0
    local reader = {}

    function reader:Read(bits)
        assert(bits >= 1 and bits <= MAX_BITS, "bit width must be 1 to 46")

        while bufferBits < bits do
            local digit = DIGITS[text:sub(pos, pos)]
            if digit == nil then
                return nil
            end
            buffer = buffer + digit * 2 ^ bufferBits
            bufferBits = bufferBits + 6
            pos = pos + 1
        end

        local value = buffer % 2 ^ bits
        buffer = (buffer - value) / 2 ^ bits
        bufferBits = bufferBits - bits
        return value
    end

    return reader
end

-- Fletcher-style checksum over the 6-bit digits of the text, as 2 characters. It detects any single changed
-- character and two swapped neighbours. nil on a character outside the alphabet
local function Checksum(text)
    local a, b = 0, 0
    for pos = 1, #text do
        local digit = DIGITS[text:sub(pos, pos)]
        if digit == nil then
            return nil
        end
        a = (a + digit) % 64
        b = (b + a) % 64
    end
    return CHARS[a] .. CHARS[b]
end

MapRadarBitPacking = {
    NewWriter = NewBitWriter,
    NewReader = NewBitReader,
    Checksum = Checksum
}
