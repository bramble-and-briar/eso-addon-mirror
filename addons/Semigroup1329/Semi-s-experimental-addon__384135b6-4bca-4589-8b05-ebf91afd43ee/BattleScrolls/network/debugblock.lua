-----------------------------------------------------------
-- Debug Block
-- Data that only helps to check the add-on itself. In a build with debugUploads it travels beside a share, in the
-- same URL when there is room (network/shareurl.lua). The web service stores the bytes unread and shows them nowhere.
--
-- The block is raw-DEFLATE compressed JSON. The server and the share format know nothing about its fields, so a
-- field can be added or dropped here without touching either.
-----------------------------------------------------------

if not BattleScrollsEnvironment.enabled or not BattleScrollsEnvironment.debugUploads then
    return
end

BattleScrolls = BattleScrolls or {}

---@class BattleScrollsDebugBlock
local debugBlock = {}
BattleScrolls.debugBlock = debugBlock

---@class DebugFight
---@field timestampS number|nil
---@field durationMs number|nil
---@field displayName string|nil
---@field members SeenMember[]|nil What the client saw of the group, members with their own data included

---@param char string
---@return string
local function escapeChar(char)
    return string.format("\\u%04x", char:byte())
end

---@param value any
---@param out string[]
local function appendJson(value, out)
    if type(value) == "table" then
        local isList = #value > 0 or next(value) == nil
        out[#out + 1] = isList and "[" or "{"
        local first = true
        for key, item in (isList and ipairs or pairs)(value) do
            if not first then out[#out + 1] = "," end
            first = false
            if not isList then
                appendJson(tostring(key), out)
                out[#out + 1] = ":"
            end
            appendJson(item, out)
        end
        out[#out + 1] = isList and "]" or "}"
    elseif type(value) == "string" then
        out[#out + 1] = '"' .. value:gsub('[%c"\\]', escapeChar) .. '"'
    else
        out[#out + 1] = tostring(value)
    end
end

---@return number|nil version Number of this add-on build
local function getBuild()
    local manager = GetAddOnManager()
    for index = 1, manager:GetNumAddOns() do
        if manager:GetAddOnInfo(index) == BattleScrollsEnvironment.addonName then
            return manager:GetAddOnVersion(index)
        end
    end
    return nil
end

---The part of the block for one fight. Kept as text, a large archive's fights take a fraction of their size as tables
---@param fight DebugFight
---@return string
function debugBlock.encodeFight(fight)
    local out = {}
    appendJson(fight, out)
    return table.concat(out)
end

---@param fights string[] From encodeFight
---@return string
local function encodeBlock(fights)
    local saved = BattleScrolls.storage.savedVariables
    local out = { '{"fights":[' }
    for index, fight in ipairs(fights) do
        out[#out + 1] = index > 1 and "," or ""
        out[#out + 1] = fight
    end
    out[#out + 1] = "]"
    for key, value in pairs({
        build = getBuild(),
        createdAtS = GetTimeStamp(),
        effectChecks = saved.effectChecks,
        crutchMarks = saved.crutchMarks,
        resourceTraces = saved.resourceTraces,
        gaugeSplit = BattleScrolls.gaugeSplit and BattleScrolls.gaugeSplit.getReport(),
    }) do
        out[#out + 1] = ',"' .. key .. '":'
        appendJson(value, out)
    end
    out[#out + 1] = "}"
    return table.concat(out)
end

---Builds the block for a share of these fights
---@param fights string[] From encodeFight
---@return Effect Effect resolving to the bytes
function debugBlock.buildAsync(fights)
    return BattleScrolls.deflate.compressAsync(encodeBlock(fights), 6)
end
