-- Approximate constants for PUC-Rio Lua 5.3/5.4 on 64-bit.
local TABLE_BASE_BYTES = 56     -- empty table overhead
local TVALUE_BYTES     = 16     -- one array slot (8-byte value + 8-byte tag)
local HASH_NODE_BYTES  = 32     -- one hash entry (key TValue + value TValue + next pointer)

-- String constants for KEYS only (values are assumed to already exist elsewhere)
local STRING_OVERHEAD   = 24    -- TString header, approx.
local STRING_TERMINATOR = 1     -- trailing '\0'

-- Helper: Lua array sizes are usually rounded up to the next power of two.
local function nextPowerOfTwo(n)
    if n <= 0 then return 0 end
    local p = 1
    while p < n do
        p = p * 2
    end
    return p
end

local function calcTableBytes(tbl, visitedTables)
    if type(tbl) ~= "table" or visitedTables[tbl] then
        return 0
    end
    visitedTables[tbl] = true

    local arrayCount = #tbl
    local hashCount = 0
    local bytes = TABLE_BASE_BYTES

    for key, value in pairs(tbl) do
        if type(key) == "string" then
            bytes = bytes + STRING_OVERHEAD + #key + STRING_TERMINATOR
        elseif type(key) ~= "number" or key < 1 or key > arrayCount or key % 1 ~= 0 then
            hashCount = hashCount + 1
        end

        if type(value) == "table" then
            bytes = bytes + calcTableBytes(value, visitedTables)
        end
    end

    if arrayCount > 0 then
        bytes = bytes + nextPowerOfTwo(arrayCount) * TVALUE_BYTES
    end
    if hashCount > 0 then
        bytes = bytes + nextPowerOfTwo(hashCount) * HASH_NODE_BYTES
    end

    return bytes
end

local function calcCacheEntryBytes(key, v)
    local totalBytes = 0

    if type(key) == "string" then
        totalBytes = totalBytes + STRING_OVERHEAD + #key + STRING_TERMINATOR
    end

    totalBytes = totalBytes + calcTableBytes(v, {})

    return totalBytes
end

--- Approximates memory of a single cached query entry, including its key.
--- Cached entries are immutable, so this only needs to be calculated when an entry is added.
function IMP_ApproxCacheEntryMemory(key, value)
    return calcCacheEntryBytes(key, value)
end

-- Approximates memory of the whole 'cache' map (useful for diagnostics).
--[[
function ApproxCacheMemory(cache)
    local totalBytes = TABLE_BASE_BYTES
    local entryCount = 0

    for key, v in pairs(cache) do
        entryCount = entryCount + 1
        totalBytes = totalBytes + calcCacheEntryBytes(key, v)
    end

    -- The root 'cache' table hash part: rounded-up hash nodes for the keys
    if entryCount > 0 then
        totalBytes = totalBytes + nextPowerOfTwo(entryCount) * HASH_NODE_BYTES
    end

    return totalBytes
end
--]]

-- TODO: Recheck/adjust
