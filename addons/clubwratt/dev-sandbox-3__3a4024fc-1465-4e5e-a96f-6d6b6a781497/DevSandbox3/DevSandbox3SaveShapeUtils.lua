-- DevSandbox3SaveShapeUtils.lua: the made-up saved data of the save cost probe, built piece by piece (pure: values in,
-- values out; DevSandbox3SaveProbeActions.lua decides when a piece is made and where the result goes).
--
-- The shapes differ from one another in one thing at a time, so that the save's frame can be put down to it: `small`
-- holds the entries of `flat` in 5,000 tables more, `named` the tables of `small` under plain names, `short` about as
-- many entries as `flat` with 5 MB of text in them, `long` those 5 MB in few strings (Guild Market's shape), `long15`
-- three times `long`.
--
-- Only what the console's save is known to take: strings under 1,900 bytes of plain ASCII, keys that are whole
-- numbers of 1 or more or plain names, whole numbers.
local ShapeUtils = {}

local MB = 1024 * 1024
local NAMES = { "alpha", "bravo", "charlie", "delta", "echo", "foxtrot", "golf", "hotel", "india", "juliet" }
local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
local PIECES = 64       -- the ready-made pieces a string is put together from
local NUMBER_LENGTH = 8 -- a string begins with its own number, so that no two are the same string

---@class DevSandbox3SaveShape
---@field id string
---@field label string           the words on its settings row and in the log
---@field tables integer|nil     of numbers: how many tables, each of `perTable`
---@field perTable integer
---@field named boolean|nil      the numbers stand under NAMES
---@field bytes integer|nil      of text: how much in all, in strings of `length`
---@field length integer|nil     NUMBER_LENGTH + a whole number of pieces of `piece` characters
---@field piece integer|nil
---@field batch integer          entries made between two looks at the clock
---@field poolMB integer         room it is given in the add-on pool, building included (reckoned, not measured)

---@type DevSandbox3SaveShape[]
ShapeUtils.SHAPES = {
    { id = "flat", label = "50,000 numbers in one list", tables = 1, perTable = 50000, batch = 500, poolMB = 3 },
    { id = "small", label = "50,000 numbers in 5,000 lists", tables = 5000, perTable = 10, batch = 200, poolMB = 4 },
    { id = "named", label = "50,000 numbers under names in 5,000 tables", tables = 5000, perTable = #NAMES, named = true, batch = 200, poolMB = 6 },
    { id = "short", label = "5 MB of text in short strings", bytes = 5 * MB, length = 100, piece = 23, perTable = 1000, batch = 50, poolMB = 10 },
    { id = "long", label = "5 MB of text in long strings", bytes = 5 * MB, length = 1790, piece = 33, perTable = 1000, batch = 5, poolMB = 8 },
    { id = "long15", label = "15 MB of text in long strings", bytes = 15 * MB, length = 1790, piece = 33, perTable = 1000, batch = 5, poolMB = 22 },
}

---The next of a fixed run of whole numbers (Park and Miller's generator: every product stays exact in a double).
local function Next(job)
    job.seed = job.seed * 16807 % 2147483647
    return job.seed
end

---@param shape DevSandbox3SaveShape
function ShapeUtils.Begin(shape)
    local job = { shape = shape, seed = 20261230, root = {}, list = nil, strings = 0, bytes = 0, tables = 1, entries = 0, made = 0 }
    if shape.bytes then
        job.total = math.ceil(shape.bytes / shape.length)
        job.scratch, job.pieces = {}, {}
        local letters = {}
        for i = 1, PIECES do
            for j = 1, shape.piece do
                local at = Next(job) % #ALPHABET + 1
                letters[j] = string.sub(ALPHABET, at, at)
            end
            job.pieces[i] = table.concat(letters, "", 1, shape.piece)
        end
    else
        job.total = shape.tables * shape.perTable
    end
    return job
end

local function Text(job)
    local shape, scratch = job.shape, job.scratch
    local count = (shape.length - NUMBER_LENGTH) / shape.piece
    scratch[1] = string.format("%08d", job.made)
    for i = 2, count + 1 do scratch[i] = job.pieces[Next(job) % PIECES + 1] end
    return table.concat(scratch, "", 1, count + 1)
end

---Make one batch more.
---@return boolean done
function ShapeUtils.Step(job)
    local shape = job.shape
    for _ = 1, math.min(shape.batch, job.total - job.made) do
        local place = job.made % shape.perTable + 1
        job.made = job.made + 1
        if place == 1 then
            job.list = {}
            job.root[#job.root + 1] = job.list
            job.tables, job.entries = job.tables + 1, job.entries + 1
        end
        if shape.bytes then
            local text = Text(job)
            job.list[place] = text
            job.strings, job.bytes = job.strings + 1, job.bytes + #text
        else
            job.list[shape.named and NAMES[place] or place] = Next(job) % 1000000
        end
        job.entries = job.entries + 1
    end
    return job.made >= job.total
end

DevSandbox3.SaveShapeUtils = ShapeUtils
