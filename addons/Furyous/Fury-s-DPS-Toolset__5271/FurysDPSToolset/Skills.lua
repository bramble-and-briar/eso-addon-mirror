-- Fury's DPS Toolset - what your bars hold
-- Read from the game's own skill and item text, so no list of skills or sets is kept here.
-- From both bars:
--   effects to keep up   a slotted skill (not an ultimate, not a channel) whose effect lasts 8
--                        seconds or longer. It counts as up for that long after each cast.
--   finisher             a skill whose text gives more damage against an enemy below a share of
--                        its health (the words looked for are in the language files, MATCH_* ids)
--   ultimates            the cost of the most expensive one slotted: your ultimate is "ready" when
--                        you have that much (Albert 2026-12-21)
--   weapon enchants      the enchant on each bar's weapons, its cooldown (4 seconds, shorter by
--                        the Infused trait's own number), and whether a poison is on that bar (a
--                        poison takes the enchant's place)

local DT = FurysDPSToolset
local S = {}
DT.Skills = S

local BARS = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }
S.BARS = BARS
local KEEP_MIN_MS = 8000
local ENCHANT_CD = 4000
local GCD_MS = 1000
local WEAPONS = {
    [HOTBAR_CATEGORY_PRIMARY] = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, poison = EQUIP_SLOT_POISON },
    [HOTBAR_CATEGORY_BACKUP] = { EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF, poison = EQUIP_SLOT_BACKUP_POISON },
}

-- The match words for this client (MATCH_* ids in the language files): comma-separated, lower case.
local words = {}
local function Words(id)
    local list = words[id]
    if list then return list end
    list = {}
    for word in string.gmatch(GetString(id), "[^,]+") do list[#list + 1] = word end
    words[id] = list
    return list
end

local function HasWord(low, id)
    for _, word in ipairs(Words(id)) do
        if string.find(low, word, 1, true) then return true end
    end
    return false
end

local function Plain(text)
    text = string.gsub(text or "", "|c%x%x%x%x%x%x", "")
    return (string.gsub(text, "|r", ""))
end

-- The ability on a slot, or 0 (scribed skills give their real ability).
function S.SlotAbility(slot, bar)
    local kind, id = GetSlotType(slot, bar), GetSlotBoundId(slot, bar)
    if kind == ACTION_TYPE_CRAFTED_ABILITY then return GetAbilityIdForCraftedAbilityId(id) end
    if kind ~= ACTION_TYPE_ABILITY then return 0 end
    return id
end

-- A finisher's line: the share of health (10 to 60) its text names next to a "below" word and
-- the word for health. nil when the text has none.
local function FinisherLine(low)
    local best
    local init = 1
    while true do
        local s, e, num = string.find(low, "(%d+)%s*%%", init)
        if not s then break end
        local n = tonumber(num)
        if n and n >= 10 and n <= 60 then
            local around = string.sub(low, math.max(1, s - 40), math.min(#low, e + 40))
            if HasWord(around, SI_FURYSDPSTOOLSET_MATCH_BELOW) and HasWord(around, SI_FURYSDPSTOOLSET_MATCH_HEALTH) then
                if not best or n > best then best = n end
            end
        end
        init = e + 1
    end
    return best
end

local function ReadSkill(id, slot, bar)
    local channeled, t1, t2 = GetAbilityCastInfo(id, nil, "player")
    local info = {
        id = id, bar = bar, slot = slot,
        name = zo_strformat(SI_ABILITY_NAME, GetAbilityName(id)),
        icon = GetAbilityIcon(id),
        dur = GetAbilityDuration(id, nil, "player") or 0,
        castMs = math.max(t1 or 0, t2 or 0),
        channeled = channeled == true,
        ult = slot == LibFury.ULT_SLOT,
    }
    -- how long until the next action can start: the global cooldown, or a longer cast or channel
    info.busyMs = math.max(GCD_MS, info.castMs)
    info.line = FinisherLine(zo_strlower(Plain(GetAbilityDescription(id, nil, "player"))))
    info.keep = not info.ult and not info.channeled and info.dur >= KEEP_MIN_MS
    return info
end

local function ReadEnchants(sk)
    for _, bar in ipairs(BARS) do
        local slots = WEAPONS[bar]
        local poison = GetItemLink(BAG_WORN, slots.poison) ~= ""
        for _, slot in ipairs(slots) do
            local link = GetItemLink(BAG_WORN, slot)
            if link ~= "" then
                local _, header = GetItemLinkEnchantInfo(link)
                header = zo_strformat("<<1>>", header or "")
                if header ~= "" then
                    local cd = ENCHANT_CD
                    local traitType, traitText = GetItemLinkTraitInfo(link)
                    if traitType == ITEM_TRAIT_TYPE_WEAPON_INFUSED then
                        local last
                        for n in string.gmatch(Plain(traitText), "(%d+)") do last = tonumber(n) end
                        if last and last > 0 and last < 100 then cd = cd * (1 - last / 100) end
                    end
                    sk.enchants[#sk.enchants + 1] = { bar = bar, name = header, low = zo_strlower(header), cd = cd, poison = poison }
                end
            end
        end
    end
end

function S.Scan()
    local sk = { skills = {}, byAbility = {}, byName = {}, rows = {}, enchants = {}, ultCost = 0, ults = 0, slotted = 0 }
    for _, bar in ipairs(BARS) do
        for slot = LibFury.FIRST_SKILL_SLOT, LibFury.ULT_SLOT do
            local id = S.SlotAbility(slot, bar)
            if id ~= 0 then
                sk.slotted = sk.slotted + 1
                local info = sk.byAbility[id]
                if not info then
                    info = ReadSkill(id, slot, bar)
                    sk.byAbility[id] = info
                    sk.skills[#sk.skills + 1] = info
                    if not sk.byName[info.name] then
                        sk.byName[info.name] = info
                        if info.keep then sk.rows[#sk.rows + 1] = info end
                    end
                    if info.line and (not sk.line or info.line > sk.line) then sk.line = info.line end
                end
                if slot == LibFury.ULT_SLOT then
                    sk.ults = sk.ults + 1
                    local cost = GetSlotAbilityCost(slot, COMBAT_MECHANIC_FLAGS_ULTIMATE, bar)
                    if cost > sk.ultCost then sk.ultCost = cost end
                end
            end
        end
    end
    ReadEnchants(sk)
    return sk
end

-- One shared copy for read-only users, read again only when bars or worn gear changed.
local cache, cacheSig = nil, nil
local sigParts = {}
function S.Cached()
    local n = 0
    for _, bar in ipairs(BARS) do
        for slot = LibFury.FIRST_SKILL_SLOT, LibFury.ULT_SLOT do
            n = n + 1; sigParts[n] = GetSlotBoundId(slot, bar)
        end
    end
    for slot = 0, GetBagSize(BAG_WORN) - 1 do
        n = n + 1; sigParts[n] = GetItemId(BAG_WORN, slot)
    end
    for i = #sigParts, n + 1, -1 do sigParts[i] = nil end
    local sig = table.concat(sigParts, ",")
    if not cache or sig ~= cacheSig then cache, cacheSig = S.Scan(), sig end
    return cache
end

-- The weapon enchant an ability name belongs to: the enchant's own name on the item holds it
-- (or the other way round). nil for anything else.
function S.EnchantFor(sk, abilityName)
    local low = zo_strlower(abilityName or "")
    if low == "" then return nil end
    for _, e in ipairs(sk.enchants) do
        if string.find(e.low, low, 1, true) or string.find(low, e.low, 1, true) then return e end
    end
    return nil
end

-- /fdps skills: what the addon read from your bars and weapons.
function DT.PrintSkills()
    local sk = S.Scan()
    DT.Msg(GetString(SI_FURYSDPSTOOLSET_SKILLS_READ))
    for _, info in ipairs(sk.skills) do
        local tags = {}
        if info.keep then tags[#tags + 1] = string.format(GetString(SI_FURYSDPSTOOLSET_SKILLS_KEEP), zo_round(info.dur / 1000)) end
        if info.line then tags[#tags + 1] = string.format(GetString(SI_FURYSDPSTOOLSET_SKILLS_FINISHER), info.line) end
        if info.ult then tags[#tags + 1] = GetString(SI_FURYSDPSTOOLSET_ULTIMATE) end
        DT.Msg(info.name .. (#tags > 0 and (": " .. table.concat(tags, ", ")) or ""))
    end
    if sk.ults > 0 then DT.Msg(string.format(GetString(SI_FURYSDPSTOOLSET_SKILLS_ULT_COST), sk.ultCost)) end
    for _, e in ipairs(sk.enchants) do
        DT.Msg(string.format(GetString(SI_FURYSDPSTOOLSET_SKILLS_ENCHANT), e.name, DT.Theme.Fmt("%.1f", e.cd / 1000)))
    end
end
