-- Strendant's Runes - reading the game: resources, ultimate, quickslot, food, werewolf, buffs,
-- the effect rings, skill matching, cooldowns, crowd control, DoTs; Poll() runs 10x a second

local R = StrendantsRunes
local I = R.I
local Clamp, Lower, st, RT, EachRune = I.Clamp, I.Lower, I.st, I.RT, I.EachRune
local atan2 = I.atan2
local BARS = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }
local PT_STAM = POWERTYPE_STAMINA or COMBAT_MECHANIC_FLAGS_STAMINA
local PT_MAG = POWERTYPE_MAGICKA or COMBAT_MECHANIC_FLAGS_MAGICKA
local PT_HP = POWERTYPE_HEALTH or COMBAT_MECHANIC_FLAGS_HEALTH
local PT_ULT = POWERTYPE_ULTIMATE or COMBAT_MECHANIC_FLAGS_ULTIMATE

---------------------------------------------------------------------------
-- Reading the game
---------------------------------------------------------------------------

local function Frac(pt)
    if not pt then return 1, 0 end
    local cur, max, eff = GetUnitPower("player", pt)
    local m = (eff and eff > 0) and eff or max
    if not m or m <= 0 then return 1, cur or 0 end
    return Clamp((cur or 0) / m, 0, 1), cur or 0
end

-- ultimate: ready?, and how far it has charged (0..1). src: "active" (the bar you are on), "front",
-- "back" or "companion" (the companion's own ultimate and its bar)
local ULT_SLOT = (ACTION_BAR_ULTIMATE_SLOT_INDEX or 7) + 1
local FoodCount
local function UltCost(cat)
    local ok, cost
    if cat then ok, cost = pcall(GetSlotAbilityCost, ULT_SLOT, PT_ULT, cat) end
    if not (ok and type(cost) == "number" and cost > 0) and not cat then ok, cost = pcall(GetSlotAbilityCost, ULT_SLOT) end
    if not (ok and type(cost) == "number" and cost > 0) and not cat and GetActiveHotbarCategory then
        ok, cost = pcall(GetSlotAbilityCost, ULT_SLOT, PT_ULT, GetActiveHotbarCategory())
    end
    return (ok and type(cost) == "number" and cost > 0) and cost or nil
end
local function UltInfo(src)
    local unit, cat = "player", nil
    if src == "front" then cat = HOTBAR_CATEGORY_PRIMARY
    elseif src == "back" then cat = HOTBAR_CATEGORY_BACKUP
    elseif src == "companion" then
        if not (DoesUnitExist and DoesUnitExist("companion")) or not HOTBAR_CATEGORY_COMPANION then return false, nil end
        unit, cat = "companion", HOTBAR_CATEGORY_COMPANION
    end
    if not PT_ULT then return false, nil end
    local cur = GetUnitPower(unit, PT_ULT) or 0
    local cost = UltCost(cat)
    if not cost then return false, nil end
    return cur >= cost, Clamp(cur / cost, 0, 1)
end

-- the item in the quickslot: ready?, cooldown progress (0..1, nil = ready), count, icon
local function QuickslotInfo()
    local ok, ready, prog, count, icon = pcall(function()
        local slot = GetCurrentQuickslot()
        if not slot then return false end
        local cat = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
        local slotType = GetSlotType(slot, cat)
        if not slotType or slotType == ACTION_TYPE_NOTHING then return false end
        local n = GetSlotItemCount and GetSlotItemCount(slot, cat)
        local tex = GetSlotTexture and GetSlotTexture(slot, cat)
        if n and n <= 0 then return false, nil, 0, tex end
        local remain, duration, global = GetSlotCooldownInfo(slot, cat)
        if (not remain) or remain <= 0 or global == true then return true, nil, n, tex end
        local p = (duration and duration > 0) and Clamp(1 - remain / duration, 0, 1) or 0
        return false, p, n, tex
    end)
    if not ok then return false end
    return ready or false, prog, count, icon
end

-- the last food you ate (remembered per character): a food or drink stack in the backpack that
-- went down, followed within a few seconds by a food buff; its count gives the red outline
local foodSlots, pendingFood, prevFood = {}, nil, false
local foodCount, foodCountDirty = nil, true
local function IsFoodItem(bag, slot)
    local ty = GetItemType and GetItemType(bag, slot)
    return ty ~= nil and (ty == ITEMTYPE_FOOD or ty == ITEMTYPE_DRINK)
end
local function ScanFood()
    if not (GetBagSize and BAG_BACKPACK) then return end
    for k in pairs(foodSlots) do foodSlots[k] = nil end
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if IsFoodItem(BAG_BACKPACK, slot) then foodSlots[slot] = GetItemLink(BAG_BACKPACK, slot) end
    end
    foodCountDirty = true
end
R.ScanFood = ScanFood
local function OnBagSlot(_, bag, slot, _, _, _, change)
    if bag ~= BAG_BACKPACK then return end
    local before = foodSlots[slot]
    if before and change and change < 0 then
        pendingFood = { link = before, at = GetGameTimeMilliseconds() }
    end
    foodSlots[slot] = IsFoodItem(bag, slot) and GetItemLink(bag, slot) or nil
    foodCountDirty = true
end
R.OnBagSlot = OnBagSlot
local function FoodPoll(now)
    if st.food and pendingFood and now - pendingFood.at < 4000 and R.P then
        R.P.lastFood = pendingFood.link
        pendingFood = nil
        foodCountDirty = true
    end
    if pendingFood and now - pendingFood.at >= 4000 then pendingFood = nil end
    prevFood = st.food
end
-- how many of the last food are in the backpack (nil = not known yet)
FoodCount = function()
    if foodCountDirty then
        foodCountDirty = false
        local link = R.P and R.P.lastFood
        foodCount = nil
        if link and link ~= "" and GetItemLinkStacks then
            local bag = GetItemLinkStacks(link)
            foodCount = bag or 0
        end
    end
    return foodCount
end
R.FoodCount = function() return FoodCount() end

-- werewolf form (Update 50): Fury fills to Rampage; the ultimate pays the form's upkeep
local PT_WW = POWERTYPE_WEREWOLF or COMBAT_MECHANIC_FLAGS_WEREWOLF
local PT_MOUNT = POWERTYPE_MOUNT_STAMINA or COMBAT_MECHANIC_FLAGS_MOUNT_STAMINA
local function WerewolfInfo()
    -- (3.19.1: the game's call is IsPlayerInWerewolfForm; IsWerewolf does not exist, so the
    -- werewolf runes never came on)
    if not (IsPlayerInWerewolfForm and IsPlayerInWerewolfForm()) or not PT_WW then return false end
    local cur, max, eff = GetUnitPower("player", PT_WW)
    local m = (eff and eff > 0) and eff or ((max and max > 0) and max or 1000)
    local uf, ucur = Frac(PT_ULT)
    return true, Clamp((cur or 0) / m, 0, 1), ucur or 0, uf
end

-- food and drink buffs last 30 min to 2 h; experience scrolls and event boons are left out
local NOT_FOOD = { "experience", "xp ", " xp", "boon", "ambrosia", "crown", "eso plus" }
local function IsFood(lname, icon, startT, endT)
    local li = Lower(icon)
    if li:find("food", 1, true) or li:find("drink", 1, true) then return true end
    local dur = (endT or 0) - (startT or 0)
    if dur < 25 * 60 or dur > 150 * 60 then return false end
    for _, w in ipairs(NOT_FOOD) do if lname:find(w, 1, true) then return false end end
    return true
end

-- the player's Major / Minor effects and status effects, read with the buffs (reused tables)
st.effects = { n = 0 }
local function NoteEffect(name, startT, endT, icon)
    local p = R.ParseEffect(name)
    if not p then return end
    local es = R.EffectSettings()
    if not endT or endT <= 0 or endT <= startT then
        -- no duration: a passive or a set; never shown, greyed out in the whitelist
        if not es.perm[p.key] then es.perm[p.key] = true end
        return
    end
    if icon and icon ~= "" and es.icons[p.key] ~= icon then es.icons[p.key] = icon end
    local list = st.effects
    list.n = list.n + 1
    local e = list[list.n]
    if not e then e = {}; list[list.n] = e end
    e.p, e.startT, e.endT = p, startT, endT
end

st.buffEnds = {}            -- player buffs: end time (s) of each, in the order of st.buffs' pairs
local function ReadBuffs(unit, out, isPlayer)
    for i = #out, 1, -1 do out[i] = nil end
    local food = false
    local ends = st.buffEnds
    if isPlayer then
        st.effects.n = 0
        for i = #ends, 1, -1 do ends[i] = nil end
    end
    for i = 1, GetNumBuffs(unit) do
        local name, startT, endT, _, _, icon, _, _, _, _, id = GetUnitBuffInfo(unit, i)
        local lname = Lower(name)
        out[#out + 1] = lname
        out[#out + 1] = id or 0
        if isPlayer then
            ends[#ends + 1] = endT or 0
            if not food and IsFood(lname, icon, startT, endT) then food = true end
            NoteEffect(name, startT, endT, icon)
        end
    end
    if isPlayer then st.food = food end
end

---------------------------------------------------------------------------
-- Effect rings: filled from st.effects at every poll. Each slot gets a runtime rune of type
-- "effect" (kept per effect, so its fading carries on while it moves between slots).
---------------------------------------------------------------------------
local autoRT = setmetatable({}, { __mode = "k" })       -- ring -> { pool = {}, slots = {}, pick = {} }
local KIND_OF = { buffs = "buff", debuffs = "debuff", status = "status" }

local function AutoFor(ring)
    local a = autoRT[ring]
    if not a then a = { pool = {}, slots = {}, pick = {} }; autoRT[ring] = a end
    return a
end

-- one rune per effect (a family's buff or debuff side, or a status): its major and minor merge
local function SortGroup(x, y) return x.order < y.order end

local function FillEffectRings()
    local P = R.P
    if not P then return end
    local es = R.EffectSettings()
    local now = GetFrameTimeSeconds()
    -- status effects on you now, and the minors they bring (left out of the debuff ring)
    local suppress = nil
    for i = 1, st.effects.n do
        local e = st.effects[i]
        if e.p.kind == "status" and e.p.status.minors then
            suppress = suppress or {}
            for _, m in ipairs(e.p.status.minors) do suppress[m] = true end
        end
    end
    for _, ring in ipairs(P.rings) do
        local kind = KIND_OF[ring.auto or ""]
        if kind then
            local a = AutoFor(ring)
            local pins = ring.pins or {}
            local pinned = {}
            for si = 1, ring.count do if pins[si] then pinned[pins[si]] = si end end
            -- groups: key -> { order, symKey, major, minor, startT, endT (the one with most time left) }
            local groups = a.groups or {}
            a.groups = groups
            for k in pairs(groups) do groups[k].live = false end
            local function Add(p, startT, endT)
                local g = groups[p.key]
                if not g then g = {}; groups[p.key] = g end
                if not g.live then
                    g.live, g.major, g.minor, g.startT, g.endT = true, false, false, startT, endT
                    g.order, g.symKey, g.key = p.order, p.symKey, p.key
                end
                if p.tier == 2 then g.major = true elseif p.tier == 1 then g.minor = true end
                if endT - now > g.endT - now then g.startT, g.endT = startT, endT end
            end
            for i = 1, st.effects.n do
                local e = st.effects[i]
                local p = e.p
                if p.kind == kind and (es.show[p.key] or pinned[p.key])
                    and not (kind == "debuff" and p.tier == 1 and suppress and suppress[p.base]) then
                    Add(p, e.startT, e.endT)
                end
            end
            local anyLive = false
            for _, g in pairs(groups) do if g.live then anyLive = true break end end
            -- the setup open and nothing on you: the ticked (and pinned) effects as a sample, to place the ring
            if not anyLive and R.setupOpen then
                local list = kind == "status" and R.STATUSES or R.EFFECT_FAMILIES
                for i, f in ipairs(list) do
                    local key = (kind == "status" and "status:" or (kind .. ":")) .. f.key
                    if (kind == "status" or f[kind]) and (es.show[key] or pinned[key]) then
                        local p = { key = key, order = i, symKey = kind == "status" and key or f.key,
                                    tier = kind == "status" and 0 or 2 }
                        Add(p, now - 1, now + 1000)
                        if kind ~= "status" and i % 2 == 0 then groups[key].minor = true end
                    end
                end
            end
            -- pinned slots first (empty while their effect is not on you), then the rest in order
            for si = 1, R.MAX_SLOTS do a.slots[si] = nil end
            local rest = a.rest or {}
            a.rest = rest
            for k = #rest, 1, -1 do rest[k] = nil end
            for key, g in pairs(groups) do
                if g.live and not pinned[key] then rest[#rest + 1] = g end
            end
            table.sort(rest, SortGroup)
            local col = es.colors[kind]
            local ri = 1
            for si = 1, ring.count do
                local g
                if pins[si] then
                    g = groups[pins[si]]
                    if g and not g.live then g = nil end
                else
                    g = rest[ri]
                    ri = ri + 1
                end
                if g then
                    local vr = a.pool[g.key]
                    if not vr then vr = { type = "effect", aActive = 100, aInactive = 0 }; a.pool[g.key] = vr end
                    vr.symbol = R.EffectSymbol(g.symKey)
                    vr.color = col
                    vr.major, vr.minor = g.major, g.minor
                    -- opacity 30 % .. 100 % by the time left; blink the last seconds of longer effects
                    local dur, left = g.endT - g.startT, g.endT - now
                    local f = dur > 0 and Clamp(left / dur, 0, 1) or 1
                    vr.eAlpha = 0.3 + 0.7 * f
                    vr.eBlink = dur >= (es.blinkMin or 10) and left <= (es.blinkLast or 3)
                    a.slots[si] = vr
                end
            end
        end
    end
end
R.FillEffectRings = FillEffectRings
-- (for tests and /runes effects: read the player's effects now)
function R.ReadPlayerEffects() ReadBuffs("player", st.buffs, true); FillEffectRings() end

-- want: lowercase text (part of a name) or a number as text (ability id)
local function Matches(want, lname, id)
    if not want or want == "" then return false end
    local n = tonumber(want)
    if n then return n == id end
    return lname ~= nil and lname:find(want, 1, true) ~= nil
end

local function ProcKey(rune)
    if rune.match and rune.match ~= "" then return Lower(rune.match) end
    return Lower(rune.abilityName or "")
end

local function BuffMatch(list, key, id)
    for i = 1, #list, 2 do
        local lname, bid = list[i], list[i + 1]
        if (id and bid == id) or Matches(key, lname, bid) then return true end
    end
    return false
end

-- the matching player buff with the most time left: its end time (s, 0 = no duration), or nil
local function BuffEnd(key, id)
    local list, ends = st.buffs, st.buffEnds
    local best
    for i = 1, #list, 2 do
        local lname, bid = list[i], list[i + 1]
        if (id and bid == id) or Matches(key, lname, bid) then
            local e = ends[(i + 1) / 2] or 0
            if not best or e == 0 or (best ~= 0 and e > best) then best = e end
        end
    end
    return best
end

local function HasBuffId(ids)
    local list = st.buffs
    for i = 2, #list, 2 do
        local bid = list[i]
        for _, id in ipairs(ids) do if bid == id then return true end end
    end
    return false
end

local function AlertListMatch(rune, lname, id)
    for _, e in ipairs(rune.list or {}) do
        if e.on and Matches(Lower(e.name), lname, id) then return true end
    end
    return false
end

-- the slot (bar, index) where a skill sits, or nil. The bars are read into a small table
-- at most every 2 s (or right after they change), not on every check.
local slotMap, slotMapAt = {}, -1e9
function R.InvalidateSlots() slotMapAt = -1e9 end
local function FindSlot(id)
    if not id then return nil end
    local now = GetGameTimeMilliseconds()
    if now - slotMapAt > 2000 then
        slotMapAt = now
        slotMap = {}
        for _, cat in ipairs(BARS) do
            for slot = 3, 8 do
                local ok, bound = pcall(GetSlotBoundId, slot, cat)
                if ok and bound and bound > 0 and not slotMap[bound] then slotMap[bound] = { slot, cat } end
            end
        end
    end
    local e = slotMap[id]
    if e then return e[1], e[2] end
end

-- on cooldown?, and how far the cooldown has run (0..1)
local function OnCooldown(id)
    local slot, cat = FindSlot(id)
    if not slot then return false, nil end
    local ok, remain, duration, global = pcall(GetSlotCooldownInfo, slot, cat)
    if not (ok and type(remain) == "number" and remain > 0 and not global) then return false, nil end
    if type(duration) == "number" and duration > 0 then return true, Clamp(1 - remain / duration, 0, 1) end
    return true, nil
end

-- crowd control on the player
local CC = {}
for _, k in ipairs(R.CC_KINDS) do CC[k[1]] = { imm = k[3], fixed = k[4] } end
st.cc = {}
for key in pairs(CC) do st.cc[key] = { on = false, untilT = 0, immUntil = 0, fixedUntil = 0 } end
local HARD_CC = { "stun", "fear", "charm", "pull", "knockback" }

local function CcStart(kind, untilT)
    local s = st.cc[kind]
    if not s then return end
    local now = GetGameTimeMilliseconds()
    if CC[kind].fixed > 0 then s.fixedUntil = now + CC[kind].fixed * 1000 return end
    s.on = true
    s.untilT = math.max(s.untilT, untilT or (now + 3000))
end

local function CcEnd(kind)
    local s = st.cc[kind]
    if not (s and s.on) then return end
    s.on = false
    s.untilT = 0
    if CC[kind].imm > 0 then s.immUntil = GetGameTimeMilliseconds() + CC[kind].imm * 1000 end
end
R.CcStart, R.CcEnd = CcStart, CcEnd

-- DoT still running? 1) the action bar timer of the slotted skill, 2) effects we saw the player apply
-- DoT running?, and how far it has run from application to expiry (0..1)
local function DotActive(rune, t)
    local id = rune.abilityId
    if id and GetActionSlotEffectTimeRemaining then
        local slot, cat = FindSlot(id)
        if slot then
            local ok, rem = pcall(GetActionSlotEffectTimeRemaining, slot, cat)
            if ok and type(rem) == "number" and rem > 0 then
                local okD, dur = pcall(GetActionSlotEffectDuration or function() return nil end, slot, cat)
                if okD and type(dur) == "number" and dur > 0 then return true, Clamp(1 - rem / dur, 0, 1) end
                return true, nil
            end
        end
    end
    local now = GetFrameTimeSeconds()
    local best
    for k, e in pairs(t.dot) do
        if e[2] > now then
            if not best or e[2] > best[2] then best = e end
        else
            t.dot[k] = nil
        end
    end
    if best then
        local len = best[2] - best[1]
        return true, (len > 0 and len < 3000) and Clamp((now - best[1]) / len, 0, 1) or nil
    end
    if BuffMatch(st.buffs, ProcKey(rune), id) then return true, nil end
    return false, nil
end

-- Map positions: learn whether the heading angle turns clockwise or counter-clockwise
-- on the map, by comparing the character's heading with the direction it walks.
local mapCal = { cw = 0, ccw = 0 }
local function TargetHeading(dx, dy)
    if mapCal.cw > mapCal.ccw then return atan2(dx, -dy) end
    return atan2(-dx, -dy)
end
local function LearnMapHeading()
    local ok, x, y, h = pcall(GetMapPlayerPosition, "player")
    if not ok or not x or not h then return end
    if mapCal.x then
        local dx, dy = x - mapCal.x, y - mapCal.y
        if dx * dx + dy * dy > 1e-10 then
            mapCal.ccw = mapCal.ccw + math.cos(atan2(-dx, -dy) - h)
            mapCal.cw = mapCal.cw + math.cos(atan2(dx, -dy) - h)
        end
    end
    mapCal.x, mapCal.y = x, y
end

---------------------------------------------------------------------------
-- 3.20: block. Blocking costs magicka with Stormweaver's Cavort (mythic, checked when the worn
-- gear changes) or with a frost staff in hand and the Tri Focus passive; stamina otherwise.
---------------------------------------------------------------------------
local stormweaver = false
function I.CheckGear()
    if not GetItemLinkSetInfo then return end
    local ok, _, _, _, n = pcall(GetItemLinkSetInfo, R.STORMWEAVER_LINK, true)
    stormweaver = ok and type(n) == "number" and n > 0
end
-- Tri Focus: destruction staff passive (weapon skills 2, line 5). Index 8 like Am I Blocking;
-- on an English client the name is checked and searched for if the index ever moves.
local triIdx
local function TriFocusIndex()
    if triIdx then return triIdx end
    triIdx = 8
    if GetSkillAbilityInfo and GetNumSkillAbilities then
        local okN, nAb = pcall(GetNumSkillAbilities, 2, 5)
        local ok8, name8 = pcall(GetSkillAbilityInfo, 2, 5, 8)
        if ok8 and type(name8) == "string" and not Lower(name8):find("tri focus", 1, true) then
            for i = 1, (okN and nAb or 0) do
                local okI, name = pcall(GetSkillAbilityInfo, 2, 5, i)
                if okI and type(name) == "string" and Lower(name):find("tri focus", 1, true) then triIdx = i break end
            end
        end
    end
    return triIdx
end
local blockAt = -1e9
local function BlockRes(now)
    if now - blockAt < 500 then return end
    blockAt = now
    local mag = stormweaver
    if not mag and GetItemWeaponType and WEAPONTYPE_FROST_STAFF then
        local okP, pair = pcall(GetHeldWeaponPair)
        local slot = (okP and ACTIVE_WEAPON_PAIR_BACKUP and pair == ACTIVE_WEAPON_PAIR_BACKUP) and EQUIP_SLOT_BACKUP_MAIN or EQUIP_SLOT_MAIN_HAND
        local okW, wt = pcall(GetItemWeaponType, BAG_WORN, slot)
        if okW and wt == WEAPONTYPE_FROST_STAFF and IsSkillAbilityPurchased then
            local okS, has = pcall(IsSkillAbilityPurchased, 2, 5, TriFocusIndex())
            mag = (okS and has) and true or false
        end
    end
    st.blockRes = mag and "magicka" or "stamina"
end

---------------------------------------------------------------------------
-- 3.20: "Catch a proc" (proc rune setup): for a while, every new buff on you and every new
-- ability id of your own hits is listed; a click in the setup makes it the rune's trigger
---------------------------------------------------------------------------
local catch = { untilT = 0, start = {}, seen = {}, list = {} }
I.catch = catch
local function Caught(kind, id, name)
    local key = kind .. ":" .. tostring(id)
    if catch.seen[key] then return end
    catch.seen[key] = true
    local icon = (GetAbilityIcon and GetAbilityIcon(id)) or ""
    if not name or name == "" then name = (GetAbilityName and GetAbilityName(id)) or "?" end
    if zo_strformat then name = zo_strformat("<<1>>", name) end
    table.insert(catch.list, 1, { kind = kind, id = id, name = name, icon = icon })
    if #catch.list > 12 then catch.list[13] = nil end
    I.Say(string.format("Caught %s: %s (%d)", kind == "buff" and "a buff" or "a hit", tostring(name), id))
    if R.setupOpen and R.RefreshSetup then R.RefreshSetup() end
end
I.Caught = Caught
function R.StartCatch()
    catch.untilT = GetGameTimeMilliseconds() + R.CATCH_SECS * 1000
    catch.start, catch.seen = {}, {}
    for i = #catch.list, 1, -1 do catch.list[i] = nil end
    for i = 2, #st.buffs, 2 do catch.start[st.buffs[i]] = true end
    I.Say(string.format("Catching procs for %d s: fight a target dummy and let your sets proc.", R.CATCH_SECS))
end
-- stop early (the button turns into "Stop catching"); what was caught stays in the list
function R.StopCatch()
    if catch.untilT <= 0 then return end
    catch.untilT = 0
    I.Say(string.format("Catch stopped: %d found. Click one in the proc rune's setup.", #catch.list))
    if R.setupOpen and R.RefreshSetup then R.RefreshSetup() end
end
function R.Catching() return GetGameTimeMilliseconds() < catch.untilT end
function R.CatchList() return catch.list end
local function CatchPoll(now)
    if catch.untilT <= 0 then return end
    if now >= catch.untilT then
        catch.untilT = 0
        I.Say(string.format("Catch finished: %d found. Click one in the proc rune's setup.", #catch.list))
        if R.setupOpen and R.RefreshSetup then R.RefreshSetup() end
        return
    end
    for i = 2, #st.buffs, 2 do
        local id = st.buffs[i]
        if id and id > 0 and not catch.start[id] then Caught("buff", id) end
    end
end

local function Poll()
    if not R.P then return end
    local now = GetGameTimeMilliseconds()
    LearnMapHeading()
    if I.GatherCompass then I.GatherCompass() end
    st.power.stamina = Frac(PT_STAM)
    st.power.magicka = Frac(PT_MAG)
    st.power.health = Frac(PT_HP)
    for _, src in ipairs(R.ULT_SOURCES) do
        local u = st.ults[src[1]]
        u.ready, u.prog = UltInfo(src[1])
    end
    st.ult, st.ultProg = st.ults.active.ready, st.ults.active.prog
    st.potion, st.potionProg, st.qsCount, st.qsIcon = QuickslotInfo()
    st.ww, st.fury, st.wwUlt, st.wwUltFrac = WerewolfInfo()
    st.mounted = (IsMounted and IsMounted()) or false
    if st.mounted and PT_MOUNT then st.power.mount = Frac(PT_MOUNT) end
    ReadBuffs("player", st.buffs, true)
    CatchPoll(now)
    local cache = I.Cache()
    if cache.block then
        BlockRes(now)
        st.shieldWall = HasBuffId(R.SHIELD_WALL_IDS)
    end
    FoodPoll(now)
    FillEffectRings()
    local hostile = DoesUnitExist("reticleover") and IsUnitAttackable("reticleover")
    if hostile then ReadBuffs("reticleover", st.tbuffs) else for i = #st.tbuffs, 1, -1 do st.tbuffs[i] = nil end end

    local anyAlert = false
    for kind, c in pairs(st.cc) do
        if c.on and now > c.untilT then CcEnd(kind) end
    end

    EachRune(function(rune)
        local t = RT(rune)
        local k = rune.type
        t.blink = false
        t.prog = nil
        t.low = false
        if R.RESOURCE[k] then
            -- mounted: the stamina rune shows the mount's stamina
            local p = ((k == "stamina" and st.mounted and st.power.mount) or st.power[k] or 1) * 100
            t.blink = p <= (rune.blink or 0)
            t.lit = t.blink or p <= (rune.lit or 0)
        elseif k == "ultimate" then
            local src = rune.src or "active"
            if st.ww and src ~= "companion" then
                -- werewolf: the ultimate fills it (the form's time), lit when Rampage is ready (full Fury),
                -- blinks before the next upkeep fails
                t.prog = st.wwUltFrac
                t.lit = st.fury >= 1
                t.blink = st.wwUlt < (rune.wwWarn or R.WW_WARN)
                if t.blink then t.lit = true end
            else
                local u = st.ults[src] or st.ults.active
                t.lit = u.ready
                t.prog = u.prog
            end
        elseif k == "potion" or k == "quickslot" then
            t.lit = st.potion
            t.prog = (not st.potion) and st.potionProg or nil
            t.low = (rune.low or R.POTION_LOW) > 0 and st.qsCount ~= nil and st.qsCount <= (rune.low or R.POTION_LOW)
            t.icon = st.qsIcon
        elseif k == "proc" then
            -- lit by a buff (its own time) or by your hit (a set proc, for rune.dur seconds);
            -- blinks the last seconds
            local remain
            if rune.trigger == "hit" then
                local left = (t.procUntil or 0) - now
                t.lit = left > 0
                if t.lit then remain = left / 1000 end
            else
                local endT = BuffEnd(ProcKey(rune), rune.abilityId)
                t.lit = endT ~= nil
                if endT and endT > 0 then remain = endT - GetFrameTimeSeconds() end
            end
            local bl = rune.blinkLast or R.PROC_BLINK
            t.blink = (t.lit and bl > 0 and remain ~= nil and remain <= bl) and true or false
        elseif k == "block" then
            -- the look of your stamina or magicka rune (whichever blocking costs now) and its
            -- blinking; lit while you block (Update reads that every frame)
            local res = st.blockRes
            local src = cache.res[res]
            local d = R.TYPE_DEFAULT[res]
            t.lookCol = src and src.color or d.color
            if src then t.lookSym = src.symbol else t.lookSym = d.symbol end
            t.lookBg = src and src.aBg or 50
            local p = (st.power[res] or 1) * 100
            t.blink = p <= ((src and src.blink) or R.RESOURCE_DEFAULT[res][2])
            t.lit = st.blocking
        elseif k == "dot" then
            local active, p = DotActive(rune, t)
            t.lit = not active
            t.prog = p
        elseif k == "cooldown" then
            if (rune.cd or 0) > 0 then
                local done = (now - (t.castAt or 0)) / (rune.cd * 1000)
                t.lit = done >= 1
                t.prog = Clamp(done, 0, 1)
            else
                local cd, p = OnCooldown(rune.abilityId)
                t.lit = not cd
                t.prog = p
            end
        elseif k == "food" then
            local missing
            if rune.match and rune.match ~= "" then
                missing = not BuffMatch(st.buffs, Lower(rune.match))
            else
                missing = not st.food
            end
            -- only when it matters: in combat, or for a while after entering a zone
            local zone = (rune.zoneSecs or R.FOOD_ZONE_SECS) * 1000
            t.lit = missing and (st.combat or now - (st.zoneAt or 0) < zone)
            local n = FoodCount()
            t.low = (rune.low or R.FOOD_LOW) > 0 and n ~= nil and n <= (rune.low or R.FOOD_LOW)
        elseif k == "cc" then
            local active, after = false, false
            for kind, on in pairs(rune.kinds or {}) do
                local c = on and st.cc[kind]
                if c then
                    if c.on then active = true end
                    if now < c.immUntil or now < c.fixedUntil then after = true end
                end
            end
            t.blink = active
            t.lit = active or after
        elseif k == "alert" then
            if hostile then
                for i = 1, #st.tbuffs, 2 do
                    if AlertListMatch(rune, st.tbuffs[i], st.tbuffs[i + 1]) then
                        t.alertUntil = now + (rune.secs or 5) * 1000
                        break
                    end
                end
            end
            t.lit = now < t.alertUntil
            if t.lit then anyAlert = true end
        end
    end)
    st.alertLit = anyAlert

    local stealth = GetUnitStealthState and GetUnitStealthState("player")
    local sneaking = stealth ~= nil and stealth ~= STEALTH_STATE_NONE
    -- mounted: everything stays (the stamina runes show the mount's stamina), unless asked to hide
    st.hidden = sneaking or (R.P and R.P.hideMounted and st.mounted) or false
end

I.Frac, I.FoodCount, I.ScanFood, I.OnBagSlot, I.IsFood = Frac, FoodCount, ScanFood, OnBagSlot, IsFood
I.KIND_OF, I.AutoFor = KIND_OF, AutoFor
I.Matches, I.ProcKey, I.BuffMatch, I.AlertListMatch = Matches, ProcKey, BuffMatch, AlertListMatch
I.HARD_CC, I.CcStart, I.CcEnd = HARD_CC, CcStart, CcEnd
I.mapCal, I.TargetHeading = mapCal, TargetHeading
I.Poll = Poll
I.FindSlot, I.BuffEnd, I.HasBuffId = FindSlot, BuffEnd, HasBuffId
