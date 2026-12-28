local ME = AllinOne
local SB = {}
ME.SharedBuilds = SB

--------------------------------------------------
-- Config
--------------------------------------------------
local MESSAGE_START = 4
local MESSAGE_PART  = 5
local MESSAGE_GOT   = 6
local FORMAT        = 2
local LEGACY_FORMAT = 1
local MAX_SHARED    = 20
local MAX_NAME      = 40
local MAX_EFFECTS   = 25
local PART_VALUES   = 6
local START_VALUES  = 4
local PENDING_MS    = 120000
local WAIT_BASE_MS  = 20000
local WAIT_PART_MS  = 3000
local MISSING_TEXT  = "They might not have All In One, might have Builds turned off, or might have LibGroupBroadcast on."
local HASH_SIZE     = 16777216
local SUBMENU_ICON  = "EsoUI/Art/Armory/buildItem_icon.dds"
local NAME_COLOR    = "FFFFFF"
local LINK_FORMAT   = "|H0:item:%d:%d:%d:%d:%d:%d:%d:0:0:0:0:0:0:0:0:0:0:0:0:%d:0|h|h"

local sendCount = 0
local pending = {}
local outgoing = {}

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function Parts()
    return ME.Builds and ME.Builds.shared
end

local function Lib()
    local lib = rawget(_G, "LibUser562")
    if lib and type(lib.SendGroupMessageInOrder) == "function" then return lib end
    return nil
end

local function Say(text)
    ME:Chat(ME:ChatPrefix("Builds") .. text)
end

local function Plain(name)
    return tostring(name or ""):gsub("^@", "")
end

local function NameHash(name)
    local hash = 5381
    name = tostring(name or ""):lower()
    for i = 1, #name do
        hash = (hash * 33 + string.byte(name, i)) % HASH_SIZE
    end
    if hash == 0 then hash = 1 end
    return hash
end

local function ValuesHash(values)
    local hash = 5381
    for i = 1, #values do
        hash = (hash * 33 + values[i]) % HASH_SIZE
    end
    return hash
end

local function Store()
    local sv = ME.savedVariables
    if type(sv.sharedBuilds) ~= "table" then sv.sharedBuilds = {} end
    return sv.sharedBuilds
end

local function Clamp(value, bits)
    value = zo_floor(tonumber(value) or 0)
    local max = 2 ^ bits - 1
    if value < 0 then return 0 end
    if value > max then return max end
    return value
end

local function LinkFields(link)
    local fields = {}
    local body = type(link) == "string" and link:match("|H%d:item:([%d:%-]+)|h") or nil
    if not body then return nil end
    for field in body:gmatch("([%-]?%d+)") do fields[#fields + 1] = tonumber(field) or 0 end
    return fields
end

local function ItemLink(itemId, subtype, level, enchantId, enchantSub, enchantLevel, transmute, condition)
    return string.format(LINK_FORMAT, itemId or 0, subtype or 0, level or 0, enchantId or 0,
        enchantSub or 0, enchantLevel or 0, transmute or 0, condition or 0)
end

--------------------------------------------------
-- Group
--------------------------------------------------
local function GroupTagFor(displayName)
    if not IsUnitGrouped("player") then return nil end
    local want = Plain(displayName):lower()
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and Plain(GetUnitDisplayName(tag)):lower() == want then return tag end
    end
    return nil
end

local function ChannelReady()
    local lib = Lib()
    if not lib then return false end
    local ok, holder = lib:StartGroupChannel()
    if ok then return true end
    if holder then
        Say("Turn off " .. tostring(holder) .. " in Add-Ons to share builds.")
    else
        Say("Can't share builds right now. Try again soon.")
    end
    return false
end

--------------------------------------------------
-- Encoding
--------------------------------------------------
local WORD_BITS = 30

local function BitLength(value)
    local length = 0
    while value >= 1 do
        value = zo_floor(value / 2)
        length = length + 1
    end
    return length
end

local function Writer()
    local words = {}
    local acc, used = 0, 0
    local writer = {}
    function writer.Push(value, bits)
        value = Clamp(value, bits)
        while bits > 0 do
            local take = zo_min(bits, WORD_BITS - used)
            local size = 2 ^ take
            acc = acc + (value % size) * (2 ^ used)
            value = zo_floor(value / size)
            bits = bits - take
            used = used + take
            if used == WORD_BITS then
                words[#words + 1] = acc
                acc, used = 0, 0
            end
        end
    end
    function writer.PushVar(value)
        value = Clamp(value, 24)
        local length = BitLength(value)
        writer.Push(length, 5)
        if length > 0 then writer.Push(value, length) end
    end
    function writer.Values()
        if used > 0 then
            words[#words + 1] = acc
            acc, used = 0, 0
        end
        return words
    end
    return writer
end

local BITS = {
    count     = 8,
    ability   = 22,
    item      = 22,
    line      = 16,
    star      = 16,
    stat      = 8,
    statValue = 22,
    effect    = 22,
}

local function PushName(w, name)
    name = tostring(name or ""):sub(1, MAX_NAME)
    w.Push(#name, 6)
    for i = 1, #name do w.Push(string.byte(name, i), 8) end
end

local function MasteryFor(build)
    local list, lineId = {}, nil
    for _, entry in ipairs(ME.Builds.share.Skills(build)) do
        local lineData = entry.l and SKILLS_DATA_MANAGER:GetSkillLineDataById(entry.l)
        local isMastery = lineData and lineData.IsClassMastery and lineData:IsClassMastery()
        local skillData = isMastery and lineData:GetSkillDataByIndex(entry.i)
        if skillData and skillData:IsPassive() then
            local progression = skillData:GetProgressionData(entry.r or 1)
            local abilityId = progression and progression:GetAbilityId() or entry.a
            if abilityId and abilityId ~= 0 then
                list[#list + 1] = abilityId
                lineId = lineId or entry.l
            end
        end
    end
    return list, lineId
end

local function Encode(build)
    local parts = Parts()
    local w = Writer()
    w.Push(FORMAT, 4)
    PushName(w, build.name)
    local saved = build.saved or GetTimeStamp()
    w.Push(saved % 65536, 16)
    w.Push(zo_floor(saved / 65536), 16)

    local first, last = parts.SlotRange()
    for _, category in ipairs(parts.Bars) do
        local savedBar = build.bars and build.bars[category] or {}
        for slot = first, last do
            w.Push(parts.SlotAbility(savedBar[slot]) or 0, BITS.ability)
        end
    end

    local lines = build.lines or {}
    w.Push(zo_min(#lines, 5), 3)
    for i = 1, zo_min(#lines, 5) do w.Push(lines[i], BITS.line) end

    local attributes = build.attributes or {}
    w.Push(attributes[ATTRIBUTE_HEALTH], 7)
    w.Push(attributes[ATTRIBUTE_MAGICKA], 7)
    w.Push(attributes[ATTRIBUTE_STAMINA], 7)

    local stones = build.mundus or {}
    w.Push(zo_min(#stones, 2), 2)
    for i = 1, zo_min(#stones, 2) do w.Push(stones[i], 8) end

    local mastery, masteryLine = MasteryFor(build)
    w.Push(masteryLine or 0, BITS.line)
    w.Push(zo_min(#mastery, 20), 5)
    for i = 1, zo_min(#mastery, 20) do w.Push(mastery[i], BITS.ability) end

    local gear = {}
    for _, list in ipairs(parts.GearSlots) do
        for _, slot in ipairs(list) do
            local item = build.gear and build.gear[slot]
            local fields = item and LinkFields(item.link)
            if fields and (fields[1] or 0) > 0 then gear[#gear + 1] = { slot = slot, f = fields } end
        end
    end
    w.Push(zo_min(#gear, 20), 5)
    for i = 1, zo_min(#gear, 20) do
        local entry = gear[i]
        local f = entry.f
        local enchanted = (f[4] or 0) > 0 and 1 or 0
        w.Push(entry.slot, 5)
        w.Push(f[1], BITS.item)
        w.Push(f[2], 9)
        w.Push(f[3], 7)
        w.Push(f[7], 6)
        w.Push(enchanted, 1)
        if enchanted == 1 then
            w.Push(f[4], BITS.item)
            w.Push(f[5], 9)
            w.Push(f[6], 7)
        end
    end

    local quick = {}
    for slot, entry in pairs(build.quickslots or {}) do
        if type(entry) == "table" and (entry.t or 0) ~= 0 then quick[#quick + 1] = { slot = slot, e = entry } end
    end
    w.Push(zo_min(#quick, 15), 4)
    for i = 1, zo_min(#quick, 15) do
        local q = quick[i]
        local entry = q.e
        local id = entry.id or 0
        local f = entry.t == ACTION_TYPE_ITEM and LinkFields(entry.link) or nil
        if f then id = f[1] or id end
        w.Push(q.slot, 4)
        w.Push(entry.t, 4)
        w.Push(id, BITS.item)
        if entry.t == ACTION_TYPE_ITEM then
            w.Push(f and f[2] or 0, 9)
            w.Push(f and f[3] or 0, 7)
        end
    end

    local champion = build.champion or {}
    local stars = {}
    for slot, skillId in pairs(champion.stars or {}) do stars[#stars + 1] = { slot = slot, id = skillId } end
    w.Push(zo_min(#stars, 31), 5)
    for i = 1, zo_min(#stars, 31) do
        w.Push(stars[i].slot, 8)
        w.Push(stars[i].id, BITS.star)
    end
    local spent = {}
    for disciplineId, points in pairs(champion.spent or {}) do spent[#spent + 1] = { id = disciplineId, points = points } end
    w.Push(zo_min(#spent, 7), 3)
    for i = 1, zo_min(#spent, 7) do
        w.Push(spent[i].id, 8)
        w.Push(spent[i].points, 16)
    end
    local points = {}
    for skillId, count in pairs(champion.points or {}) do points[#points + 1] = { id = skillId, points = count } end
    table.sort(points, function(a, b) return a.id < b.id end)
    w.Push(zo_min(#points, 255), BITS.count)
    local previous = 0
    for i = 1, zo_min(#points, 255) do
        w.PushVar(points[i].id - previous)
        previous = points[i].id
        w.Push(points[i].points, 8)
    end

    local stats = {}
    for stat, value in pairs(build.stats or {}) do stats[#stats + 1] = { stat = stat, value = value } end
    w.Push(zo_min(#stats, 63), 6)
    for i = 1, zo_min(#stats, 63) do
        w.Push(stats[i].stat, BITS.stat)
        w.Push(stats[i].value, BITS.statValue)
    end

    local effects = build.effects or {}
    local count = zo_min(#effects, MAX_EFFECTS)
    w.Push(count, 5)
    for i = 1, count do
        local effect = effects[i]
        w.Push(effect.id, BITS.effect)
        w.Push(effect.food and 1 or 0, 1)
        w.Push(effect.debuff and 1 or 0, 1)
        w.Push(effect.stacks, 5)
    end

    return w.Values()
end

--------------------------------------------------
-- Decoding
--------------------------------------------------
local function LegacyReader(values)
    local index = 0
    local reader = {}
    function reader.Next()
        index = index + 1
        return values[index] or 0
    end
    return reader
end

local function Split(value, bits)
    local size = 2 ^ bits
    return value % size, zo_floor(value / size)
end

local function LegacyReadName(r)
    local length = zo_min(r.Next(), MAX_NAME)
    local bytes = {}
    for _ = 1, length, 3 do
        local value = r.Next()
        local a, rest = Split(value, 8)
        local b, c = Split(rest, 8)
        bytes[#bytes + 1] = a
        bytes[#bytes + 1] = b
        bytes[#bytes + 1] = c % 256
    end
    local chars = {}
    for i = 1, length do
        if bytes[i] and bytes[i] > 0 then chars[#chars + 1] = string.char(bytes[i]) end
    end
    return table.concat(chars)
end

local function LegacyDecode(values)
    local parts = Parts()
    local r = LegacyReader(values)
    if r.Next() ~= LEGACY_FORMAT then return nil end
    local build = { shared = true }
    build.name = LegacyReadName(r)
    if build.name == "" then build.name = "Build" end
    build.saved = r.Next()

    local first, last = parts.SlotRange()
    build.bars = {}
    for _, category in ipairs(parts.Bars) do
        local bar = {}
        for slot = first, last do
            local abilityId = r.Next()
            if abilityId > 0 then bar[slot] = { a = abilityId } end
        end
        build.bars[category] = bar
    end

    build.lines = {}
    for _ = 1, zo_min(r.Next(), 5) do build.lines[#build.lines + 1] = r.Next() end

    local health, rest = Split(r.Next(), 7)
    local magicka, stamina = Split(rest, 7)
    build.attributes = { [ATTRIBUTE_HEALTH] = health, [ATTRIBUTE_MAGICKA] = magicka, [ATTRIBUTE_STAMINA] = stamina % 128 }

    local stone1, more = Split(r.Next(), 8)
    local stone2, stoneCount = Split(more, 8)
    build.mundus = {}
    if stoneCount >= 1 then build.mundus[1] = stone1 end
    if stoneCount >= 2 then build.mundus[2] = stone2 end

    build.masteryLine = r.Next()
    if build.masteryLine == 0 then build.masteryLine = nil end
    build.mastery = {}
    for _ = 1, zo_min(r.Next(), 20) do build.mastery[#build.mastery + 1] = r.Next() end

    build.gear = {}
    for _ = 1, zo_min(r.Next(), 20) do
        local packed = r.Next()
        local slot, a = Split(packed, 5)
        local enchanted, b = Split(a, 1)
        local subtype, c = Split(b, 9)
        local level, transmute = Split(c, 7)
        local itemId = r.Next()
        local enchantId, enchantSub, enchantLevel = 0, 0, 0
        if enchanted == 1 then
            enchantId = r.Next()
            local sub, lvl = Split(r.Next(), 9)
            enchantSub, enchantLevel = sub, lvl
        end
        build.gear[slot] = {
            link = ItemLink(itemId, subtype, level, enchantId, enchantSub, enchantLevel, transmute, 10000),
        }
    end

    build.quickslots = {}
    for _ = 1, zo_min(r.Next(), 8) do
        local slot, a = Split(r.Next(), 4)
        local slotType, id = Split(a, 4)
        local entry = { t = slotType, id = id }
        if slotType == ACTION_TYPE_ITEM then
            local subtype, level = Split(r.Next(), 9)
            entry.link = ItemLink(id, subtype, level, 0, 0, 0, 0, 0)
            entry.n = GetItemLinkName(entry.link)
            entry.icon = GetItemLinkIcon(entry.link)
        elseif slotType == ACTION_TYPE_COLLECTIBLE then
            entry.n = GetCollectibleName(id)
            entry.icon = GetCollectibleIcon(id)
        else
            entry.n = ""
            entry.icon = ""
        end
        build.quickslots[slot] = entry
    end

    build.champion = { stars = {}, spent = {}, points = {} }
    for _ = 1, zo_min(r.Next(), 16) do
        local slot, id = Split(r.Next(), 8)
        build.champion.stars[slot] = id
    end
    for _ = 1, zo_min(r.Next(), 4) do
        local id, points = Split(r.Next(), 8)
        build.champion.spent[id] = points
    end
    for _ = 1, zo_min(r.Next(), 200) do
        local id, points = Split(r.Next(), 16)
        build.champion.points[id] = points
    end

    build.stats = {}
    for _ = 1, zo_min(r.Next(), 30) do
        local stat, value = Split(r.Next(), 8)
        build.stats[stat] = value
    end

    build.effects = {}
    for _ = 1, zo_min(r.Next(), MAX_EFFECTS) do
        local id, flags = Split(r.Next(), 24)
        local food, rest2 = Split(flags, 1)
        local debuff, stacks = Split(rest2, 1)
        build.effects[#build.effects + 1] = {
            id     = id,
            name   = GetAbilityName(id),
            icon   = GetAbilityIcon(id),
            food   = food == 1 or nil,
            debuff = debuff == 1 or nil,
            stacks = stacks > 1 and stacks or nil,
        }
    end
    return build
end

local function Reader(values)
    local index, acc, left = 0, 0, 0
    local reader = {}
    function reader.NextVar()
        local length = reader.Next(5)
        if length == 0 then return 0 end
        return reader.Next(length)
    end
    function reader.Next(bits)
        local value, shift = 0, 0
        while bits > 0 do
            if left == 0 then
                index = index + 1
                acc = values[index] or 0
                left = WORD_BITS
            end
            local take = zo_min(bits, left)
            local size = 2 ^ take
            value = value + (acc % size) * (2 ^ shift)
            acc = zo_floor(acc / size)
            left = left - take
            bits = bits - take
            shift = shift + take
        end
        return value
    end
    return reader
end

local function Decode(values)
    if values[1] == LEGACY_FORMAT then return LegacyDecode(values) end
    local parts = Parts()
    local r = Reader(values)
    if r.Next(4) ~= FORMAT then return nil end
    local build = { shared = true }
    local length = zo_min(r.Next(6), MAX_NAME)
    local chars = {}
    for _ = 1, length do
        local byte = r.Next(8)
        if byte > 0 then chars[#chars + 1] = string.char(byte) end
    end
    build.name = table.concat(chars)
    if build.name == "" then build.name = "Build" end
    build.saved = r.Next(16) + r.Next(16) * 65536

    local first, last = parts.SlotRange()
    build.bars = {}
    for _, category in ipairs(parts.Bars) do
        local bar = {}
        for slot = first, last do
            local abilityId = r.Next(BITS.ability)
            if abilityId > 0 then bar[slot] = { a = abilityId } end
        end
        build.bars[category] = bar
    end

    build.lines = {}
    for _ = 1, r.Next(3) do build.lines[#build.lines + 1] = r.Next(BITS.line) end

    local health, magicka, stamina = r.Next(7), r.Next(7), r.Next(7)
    build.attributes = { [ATTRIBUTE_HEALTH] = health, [ATTRIBUTE_MAGICKA] = magicka, [ATTRIBUTE_STAMINA] = stamina }

    build.mundus = {}
    for _ = 1, r.Next(2) do build.mundus[#build.mundus + 1] = r.Next(8) end

    build.masteryLine = r.Next(BITS.line)
    if build.masteryLine == 0 then build.masteryLine = nil end
    build.mastery = {}
    for _ = 1, r.Next(5) do build.mastery[#build.mastery + 1] = r.Next(BITS.ability) end

    build.gear = {}
    for _ = 1, r.Next(5) do
        local slot = r.Next(5)
        local itemId = r.Next(BITS.item)
        local subtype = r.Next(9)
        local level = r.Next(7)
        local transmute = r.Next(6)
        local enchantId, enchantSub, enchantLevel = 0, 0, 0
        if r.Next(1) == 1 then
            enchantId = r.Next(BITS.item)
            enchantSub = r.Next(9)
            enchantLevel = r.Next(7)
        end
        build.gear[slot] = {
            link = ItemLink(itemId, subtype, level, enchantId, enchantSub, enchantLevel, transmute, 10000),
        }
    end

    build.quickslots = {}
    for _ = 1, r.Next(4) do
        local slot = r.Next(4)
        local slotType = r.Next(4)
        local id = r.Next(BITS.item)
        local entry = { t = slotType, id = id }
        if slotType == ACTION_TYPE_ITEM then
            local subtype, level = r.Next(9), r.Next(7)
            entry.link = ItemLink(id, subtype, level, 0, 0, 0, 0, 0)
            entry.n = GetItemLinkName(entry.link)
            entry.icon = GetItemLinkIcon(entry.link)
        elseif slotType == ACTION_TYPE_COLLECTIBLE then
            entry.n = GetCollectibleName(id)
            entry.icon = GetCollectibleIcon(id)
        else
            entry.n = ""
            entry.icon = ""
        end
        build.quickslots[slot] = entry
    end

    build.champion = { stars = {}, spent = {}, points = {} }
    for _ = 1, r.Next(5) do
        local slot = r.Next(8)
        build.champion.stars[slot] = r.Next(BITS.star)
    end
    for _ = 1, r.Next(3) do
        local id = r.Next(8)
        build.champion.spent[id] = r.Next(16)
    end
    local previous = 0
    for _ = 1, r.Next(BITS.count) do
        local id = previous + r.NextVar()
        previous = id
        build.champion.points[id] = r.Next(8)
    end

    build.stats = {}
    for _ = 1, r.Next(6) do
        local stat = r.Next(BITS.stat)
        build.stats[stat] = r.Next(BITS.statValue)
    end

    build.effects = {}
    for _ = 1, r.Next(5) do
        local id = r.Next(BITS.effect)
        local food, debuff, stacks = r.Next(1), r.Next(1), r.Next(5)
        build.effects[#build.effects + 1] = {
            id     = id,
            name   = GetAbilityName(id),
            icon   = GetAbilityIcon(id),
            food   = food == 1 or nil,
            debuff = debuff == 1 or nil,
            stacks = stacks > 1 and stacks or nil,
        }
    end
    return build
end

--------------------------------------------------
-- Sending
--------------------------------------------------
local function Send(build, targetName)
    local parts = Parts()
    if not parts or not parts.IsOn() then
        Say("Turn on Builds to share builds.")
        return
    end
    if not IsUnitGrouped("player") then
        if targetName then
            Say("|c" .. NAME_COLOR .. Plain(targetName) .. "|r has to be in your group.")
        else
            Say("Join a group to share a build.")
        end
        return
    end
    if targetName and not GroupTagFor(targetName) then
        Say("|c" .. NAME_COLOR .. Plain(targetName) .. "|r has to be in your group.")
        return
    end
    if not ChannelReady() then return end

    local lib = Lib()
    local values = Encode(build)
    sendCount = (sendCount % 255) + 1
    local transfer = sendCount
    local target = targetName and NameHash(Plain(targetName)) or 0
    local expected = {}
    if targetName then
        expected[Plain(targetName):lower()] = Plain(targetName)
    else
        for i = 1, GetGroupSize() do
            local tag = GetGroupUnitTagByIndex(i)
            if tag and not AreUnitsEqual(tag, "player") then
                local name = Plain(GetUnitDisplayName(tag))
                if name ~= "" then expected[name:lower()] = name end
            end
        end
    end
    lib:SendGroupMessageInOrder(MESSAGE_START, transfer, #values, target,
        values[1], values[2], values[3], values[4])
    local index = START_VALUES
    local part = 0
    while index < #values do
        part = part + 1
        lib:SendGroupMessageInOrder(MESSAGE_PART, transfer * 65536 + part,
            values[index + 1], values[index + 2], values[index + 3],
            values[index + 4], values[index + 5], values[index + 6])
        index = index + PART_VALUES
    end
    local who = targetName and ("|c" .. NAME_COLOR .. Plain(targetName) .. "|r") or "your group"
    local seconds = zo_max(10, math.ceil((part + 1) * 1.25 / 5) * 5)
    Say("Sending |c" .. NAME_COLOR .. tostring(build.name) .. "|r to " .. who .. ". Takes about " .. seconds .. " seconds.")
    SB:Track(transfer, build.name, expected, targetName ~= nil, WAIT_BASE_MS + (part + 1) * WAIT_PART_MS)
end

local function NameList(names)
    local list = {}
    for _, name in pairs(names) do list[#list + 1] = "|c" .. NAME_COLOR .. name .. "|r" end
    table.sort(list)
    return table.concat(list, ", ")
end

local function Report(transfer)
    local entry = outgoing[transfer]
    if not entry then return end
    outgoing[transfer] = nil
    EVENT_MANAGER:UnregisterForUpdate(ME.name .. "_SharedBuildWait" .. transfer)
    local missing = {}
    for key, name in pairs(entry.expected) do
        if not entry.got[key] then missing[key] = name end
    end
    local buildName = "|c" .. NAME_COLOR .. tostring(entry.name) .. "|r"
    if next(missing) == nil then
        if entry.single then
            Say(NameList(entry.got) .. " got " .. buildName .. ".")
        else
            Say("Everyone in your group got " .. buildName .. ".")
        end
        return
    end
    if next(entry.got) ~= nil then Say(NameList(entry.got) .. " got " .. buildName .. ".") end
    Say(NameList(missing) .. " didn't get " .. buildName .. ". " .. MISSING_TEXT)
end

function SB:Track(transfer, name, expected, single, waitMs)
    if outgoing[transfer] then Report(transfer) end
    if next(expected) == nil then return end
    outgoing[transfer] = { name = name, expected = expected, got = {}, single = single }
    local eventName = ME.name .. "_SharedBuildWait" .. transfer
    EVENT_MANAGER:RegisterForUpdate(eventName, waitMs, function()
        EVENT_MANAGER:UnregisterForUpdate(eventName)
        Report(transfer)
    end)
end

local function OnGot(unitTag, senderHash, transfer)
    if AreUnitsEqual(unitTag, "player") then return end
    if senderHash ~= NameHash(Plain(GetDisplayName())) then return end
    local entry = outgoing[transfer]
    if not entry then return end
    local name = Plain(GetUnitDisplayName(unitTag))
    local key = name:lower()
    if not entry.expected[key] then return end
    entry.got[key] = entry.expected[key]
    for k in pairs(entry.expected) do
        if not entry.got[k] then return end
    end
    Report(transfer)
end

function SB:ShareBuild(build)
    if type(build) ~= "table" or build.clean or build.shared then return end
    Send(build)
end

function SB:ShareCurrent(displayName)
    local parts = Parts()
    if not parts then return end
    local cv = parts.CV()
    local name = cv and cv.lastBuild
    if type(name) ~= "string" or name == "" then
        name = zo_strformat("<<1>>", GetUnitName("player")) .. "'s Build"
    end
    Send(parts.Snapshot(name), displayName)
end

--------------------------------------------------
-- Receiving
--------------------------------------------------
local function SenderName(unitTag)
    return Plain(GetUnitDisplayName(unitTag))
end

local function Prune()
    local now = GetGameTimeMilliseconds()
    for key, entry in pairs(pending) do
        if now - entry.time > PENDING_MS then pending[key] = nil end
    end
end

local function SaveShared(from, values)
    local build = Decode(values)
    if not build then return end
    build.from = from
    build.hash = ValuesHash(values)
    build.received = GetTimeStamp()
    local key = from:lower() .. "|" .. build.name:lower()
    build.key = key
    local list = Store()
    for i = 1, #list do
        local old = list[i]
        if old.key == key then
            if old.hash == build.hash then return end
            table.remove(list, i)
            table.insert(list, 1, build)
            Say(ME:Accent(from) .. " updated |c" .. NAME_COLOR .. build.name
                .. "|r. It's in Builds > Shared Builds.")
            local parts = Parts()
            if parts then parts.Refresh() end
            return
        end
    end
    table.insert(list, 1, build)
    while #list > MAX_SHARED do table.remove(list) end
    Say(ME:Accent(from) .. " shared |c" .. NAME_COLOR .. build.name
        .. "|r with you. It's in Builds > Shared Builds.")
    local parts = Parts()
    if parts then parts.Refresh() end
end

local function SendGot(from, transfer)
    local lib = Lib()
    if lib then lib:SendGroupMessageInOrder(MESSAGE_GOT, NameHash(from), transfer) end
end

local function Finish(senderKey)
    local entry = pending[senderKey]
    if not entry or entry.done then return end
    for i = 1, entry.total do
        if entry.values[i] == nil then return end
    end
    entry.done = true
    pending[senderKey] = nil
    pcall(SendGot, entry.from, entry.transfer)
    pcall(SaveShared, entry.from, entry.values)
end

local function OnStart(unitTag, transfer, total, target, a, b, c, d)
    if AreUnitsEqual(unitTag, "player") then return end
    local parts = Parts()
    if not parts or not parts.IsOn() then return end
    if target ~= 0 and target ~= NameHash(Plain(GetDisplayName())) then return end
    if total < 1 or total > 2000 then return end
    Prune()
    local from = SenderName(unitTag)
    local senderKey = from:lower() .. "#" .. transfer
    local entry = { from = from, transfer = transfer, total = total, values = {}, time = GetGameTimeMilliseconds() }
    local start = { a, b, c, d }
    for i = 1, START_VALUES do
        if i <= total then entry.values[i] = start[i] end
    end
    pending[senderKey] = entry
    Finish(senderKey)
end

local function OnPart(unitTag, header, ...)
    if AreUnitsEqual(unitTag, "player") then return end
    local transfer, part = zo_floor(header / 65536), header % 65536
    local senderKey = SenderName(unitTag):lower() .. "#" .. transfer
    local entry = pending[senderKey]
    if not entry or part < 1 then return end
    local base = START_VALUES + (part - 1) * PART_VALUES
    local data = { ... }
    for i = 1, PART_VALUES do
        local index = base + i
        if index <= entry.total then entry.values[index] = data[i] or 0 end
    end
    entry.time = GetGameTimeMilliseconds()
    Finish(senderKey)
end

function SB:Listen()
    if self.listening then return end
    local lib = Lib()
    if not lib then return end
    local ok = lib:StartGroupChannel()
    if not ok then return end
    self.listening = true
    lib:RegisterGroupMessage(MESSAGE_START, OnStart)
    lib:RegisterGroupMessage(MESSAGE_PART, OnPart)
    lib:RegisterGroupMessage(MESSAGE_GOT, OnGot)
end

--------------------------------------------------
-- Player Menus
--------------------------------------------------
local function CanShareWith(dialog)
    local data = dialog.socialData
    if type(data) ~= "table" or type(data.displayName) ~= "string" or data.displayName == "" then return false end
    if Plain(data.displayName):lower() == Plain(GetDisplayName()):lower() then return false end
    local parts = Parts()
    return parts ~= nil and parts.IsOn()
end

function SB:HookPlayerMenus()
    if self.menusHooked then return end
    local base = rawget(_G, "ZO_SocialOptionsDialogGamepad")
    if not base or type(base.PopulateOptionsList) ~= "function" then return end
    self.menusHooked = true
    SecurePostHook(base, "PopulateOptionsList", function(dialog, list)
        if type(list) ~= "table" or not CanShareWith(dialog) then return end
        local displayName = dialog.socialData.displayName
        dialog:AddOption(list, dialog:BuildOptionEntry(nil, "All In One: Share Build", function()
            SB:ShareCurrent(displayName)
        end))
    end)
end

--------------------------------------------------
-- Menu
--------------------------------------------------
local function DeleteShared(build)
    local list = Store()
    for i = 1, #list do
        if list[i] == build then
            table.remove(list, i)
            break
        end
    end
    Say("Deleted |c" .. NAME_COLOR .. tostring(build.name) .. "|r from Shared Builds.")
    local window = LibUser562 and LibUser562.window
    if window and window.PopPage then window.PopPage() end
    local parts = Parts()
    if parts then parts.Refresh() end
end

local function SharedDetails(build)
    local when = build.received and GetDateStringFromTimestamp(build.received) or ""
    return "Shared by " .. ME:Accent(build.from or "") .. (when ~= "" and (" on " .. when) or "") .. "."
end

local function SharedPage(build)
    local function Off()
        local parts = Parts()
        return not (parts and parts.IsOn())
    end
    return {
        type     = "submenu",
        name     = function() return build.name .. "  |c8C8C8C" .. (build.from or "") .. "|r" end,
        disabled = Off,
        tooltip  = function() return SharedDetails(build) end,
        options  = {
            {
                type       = "button",
                name       = "Overview",
                buttonText = "Overview",
                disabled   = Off,
                tooltip    = function() return "Shows everything in this build.\n\n" .. SharedDetails(build) end,
                func       = function() if ME.Builds then ME.Builds:ShowOverview(build) end end,
            },
            {
                type       = "button",
                name       = "Delete",
                buttonText = "Delete",
                disabled   = Off,
                confirm    = function() return "Delete " .. build.name .. " from Shared Builds?" end,
                tooltip    = "Removes this build from your Shared Builds.",
                func       = function() DeleteShared(build) end,
            },
        },
    }
end

function SB:MenuOption()
    return {
        type    = "submenu",
        name    = "Shared Builds",
        icon    = SUBMENU_ICON,
        tooltip = function()
            return "Builds people in your group sent you.\n\nTo share one of yours, either:\n" .. ME:Bullets({
                    "Open it and pick " .. ME:TipName("Share"),
                    "Highlight a player in chat, Friends, your guild or your group, press " .. ME:Button("A") .. " for their options and pick " .. ME:TipName("All In One: Share Build"),
                })
                .. "\n\nYou both need to be in the same group with " .. ME:Title() .. " and Builds on.\n\n"
                .. ME:Bullets({
                    "The same build sent twice only shows once",
                    "Up to " .. MAX_SHARED .. " are kept, and the oldest goes when it's full",
                })
        end,
        options = function()
            local options = {}
            local list = Store()
            if #list == 0 then
                options[1] = { type = "header", name = "Nobody has shared a build with you yet." }
            end
            for i = 1, #list do options[#options + 1] = SharedPage(list[i]) end
            return options
        end,
    }
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function SB:Init()
    self:HookPlayerMenus()
end

function SB:OnPlayerActivated()
    self:Listen()
end

ME:RegisterFeature(SB)
