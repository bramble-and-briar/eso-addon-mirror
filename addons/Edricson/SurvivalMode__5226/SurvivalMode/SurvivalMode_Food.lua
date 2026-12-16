-- SurvivalMode_Food.lua
-- The food & drink "economy": which meals count, how much they restore, and
-- how fast that restore is absorbed. Credits never expire.
--
--   * Credits: every meal that is cooked at a provisioning station, or bought
--     from an NPC merchant, earns a credit (batch). Eating consumes the oldest
--     matching credit. Items without a credit restore nothing for hunger/thirst.
--   * Held: the "held" number per category is limited by a cap (see Held
--     credits below); it only refills when you craft or buy something.
--   * Strength: restore scales with the meal's quality (white 70% .. gold 110%)
--     and with its level relative to yours (low-level food restores less and
--     less for a high-level character, down to a configurable floor).
--   * Fullness: eating while hunger/thirst (plus food still being digested) is
--     at or above the threshold restores only a fraction.
--   * Digestion: the restore is absorbed gradually over a few minutes rather
--     than all at once, so eating several meals back to back doesn't refill
--     the bar instantly.
--
-- Credits are per character (SavedVars are account-wide), stored in
-- sv.foodCredits[characterName] as a list of
--   { itemId, category = "food"|"drink", count, source = "cooked"|"bought", time }
-- Digestion state lives in sv.digestion = { hunger = pts, thirst = pts }.

SurvivalMode = SurvivalMode or {}
local RN = SurvivalMode

local Food = {}
RN.Food = Food

local function CharKey()
    local name = zo_strformat("<<1>>", GetUnitName("player")) or ""
    return name:lower()
end

local function Clamp(v) return math.max(0, math.min(100, v)) end

-- One comparable number for "how advanced is this level/CP": plain level up to
-- 50, then 50 + Champion Points (capped at 160, where gear scaling ends).
function RN.EffectiveLevel(level, cp)
    if (level and level >= 50) or (cp or 0) > 0 then
        return 50 + math.min(cp or 0, 160)
    end
    return level or 1
end

-- ── Rule on/off (shared setting with the old "crafted-only" toggle) ─────────
function Food.IsRuleActive(sv)
    if not sv.settings.craftedOnlyEnabled then return false end
    local only = sv.settings.craftedOnlyCharacter
    if only and only ~= "" and only:lower() ~= CharKey() then return false end
    return true
end

-- ── Credits ──────────────────────────────────────────────────────────────────
local function Batches(sv)
    sv.foodCredits = sv.foodCredits or {}
    local key = CharKey()
    sv.foodCredits[key] = sv.foodCredits[key] or {}
    return sv.foodCredits[key]
end

local function CategoryOf(itemType)
    if itemType == ITEMTYPE_POTION then return "potion" end
    return (itemType == ITEMTYPE_DRINK) and "drink" or "food"
end

function Food.Count(sv, category)
    local total = 0
    for _, b in ipairs(Batches(sv)) do
        if b.category == category and not b.parked then total = total + (b.count or 0) end
    end
    return total
end

-- Grants credits for `amount` items of itemId. Returns how many were granted
-- (less than `amount` when the cap is reached).
function Food.Add(sv, itemId, itemType, amount, source)
    if not itemId or not amount or amount <= 0 then return 0 end
    -- Every crafted/bought item is valid, whatever its source and whatever the
    -- cap is. The cap is applied when the counter is calculated (GetSummary).
    local category = CategoryOf(itemType)
    local granted = amount

    table.insert(Batches(sv), {
        itemId   = itemId,
        category = category,
        count    = granted,
        source   = source,
        time     = GetTimeStamp(),
    })
    Food.RecalcHeld(sv, category)   -- crafting/buying recalculates held
    if RN.StatusBars and RN.StatusBars.Refresh then RN.StatusBars.Refresh(sv) end
    return granted
end

-- True (and spends the oldest matching credit) if the player may live on this.
-- ── Held credits ─────────────────────────────────────────────────────────────
-- Per category (food / drink / potion) the addon stores a HELD number - what the
-- counter shows as "held/cap":
--   * craft or buy something -> held is set to min(cap, valid meals you own)
--   * eat a meal             -> held goes down by 1 (even if you still own more)
--   * delete / sell          -> held is not touched, but what you can use is
--                               capped by the valid meals you still own
--   * held refills only the next time you craft or buy something
-- A meal restores hunger only while held is above 0 AND the item itself has a
-- valid (crafted/bought) credit.
local function HeldTable(sv)
    sv.foodHeld = sv.foodHeld or {}
    local key = CharKey()
    sv.foodHeld[key] = sv.foodHeld[key] or {}
    return sv.foodHeld[key]
end

function Food.RecalcHeld(sv, category)
    local cap = Food.GetCap(sv, category)
    local stock = Food.Count(sv, category)
    HeldTable(sv)[category] = (cap > 0) and math.min(cap, stock) or stock
end

-- The usable held number: the stored value, limited by the valid meals you
-- still own and by the cap.
function Food.GetHeld(sv, category)
    local t = HeldTable(sv)
    if t[category] == nil then Food.RecalcHeld(sv, category) end
    local held = math.min(t[category], Food.Count(sv, category))
    local cap = Food.GetCap(sv, category)
    if cap > 0 then held = math.min(held, cap) end
    return held
end

local function FindActive(sv, itemId)
    for i, b in ipairs(Batches(sv)) do
        if b.itemId == itemId and not b.parked and (b.count or 0) > 0 then return i, b end
    end
end

-- True if eating this item right now would restore hunger/thirst: it has a
-- valid credit (cooked/bought/found) and its category still has held meals.
-- Used to sort usable food to the top of the gamepad inventory.
function Food.IsUsable(sv, itemId, itemType)
    if not itemId then return false end
    local _, b = FindActive(sv, itemId)
    if not b then return false end
    return Food.GetHeld(sv, CategoryOf(itemType)) > 0
end

-- Returns true if eating this item counts; otherwise false plus a reason:
-- "invalid" (no crafted/bought credit for this item) or "held" (valid, but you
-- have used up your held meals - the item is still used up).
function Food.Take(sv, itemId)
    if not itemId then return false, "invalid" end
    local i, b = FindActive(sv, itemId)
    if not b then
        -- The meal may only just have come back from the bank (its credit is
        -- parked until the next sync), so sync now and try once more.
        Food.Reconcile(sv)
        i, b = FindActive(sv, itemId)
    end
    if not b then return false, "invalid" end

    local batches = Batches(sv)
    local category = b.category
    local held = Food.GetHeld(sv, category)

    b.count = b.count - 1
    if b.count <= 0 then table.remove(batches, i) end   -- the item is gone either way

    local ok = held > 0
    if ok then HeldTable(sv)[category] = held - 1 end
    if RN.StatusBars and RN.StatusBars.Refresh then RN.StatusBars.Refresh(sv) end
    if ok then return true, nil, b.source end   -- 3rd value: "cooked"/"bought"/"brewed"/"found"
    return false, "held"
end

-- Per-category summary for the UI: counts (total / cooked / bought / brewed /
-- stored away), the cap and the held number.
function Food.GetSummary(sv)
    local out = {
        food   = { count = 0, cooked = 0, bought = 0, brewed = 0, found = 0, parked = 0 },
        drink  = { count = 0, cooked = 0, bought = 0, brewed = 0, found = 0, parked = 0 },
        potion = { count = 0, cooked = 0, bought = 0, brewed = 0, found = 0, parked = 0 },
    }
    for _, b in ipairs(Batches(sv)) do
        local o = out[b.category]
        if o then
            local n = b.count or 0
            if b.parked then
                o.parked = o.parked + n
            else
                o.count = o.count + n
                o[b.source] = (o[b.source] or 0) + n
            end
        end
    end
    out.cap = Food.GetCap(sv, "food")
    out.potionCap = Food.GetCap(sv, "potion")

    for category, o in pairs({ food = out.food, drink = out.drink, potion = out.potion }) do
        o.held = Food.GetHeld(sv, category)
    end
    return out
end

function Food.FormatDuration(seconds)
    if not seconds then return "never" end
    seconds = math.max(0, seconds)
    if seconds >= 3600 then
        return string.format("%dh %dm", math.floor(seconds / 3600), math.floor((seconds % 3600) / 60))
    elseif seconds >= 60 then
        return string.format("%dm", math.floor(seconds / 60))
    end
    return "<1m"
end

-- ── Pantry capacity ──────────────────────────────────────────────────────────
-- How many meal credits can be held per category (food / drink / potion): one
-- flat number you choose in the settings (foodCreditCap, 0 = unlimited).
function Food.GetCap(sv, category)
    local flat = sv.settings.foodCreditCap
    if flat == nil then flat = 5 end
    return flat
end

-- ── Keeping credits in step with the food you carry ─────────────────────────
-- A credit belongs to a meal. When a meal leaves the backpack WITHOUT being
-- eaten, its credit must not stay active (or the counter would show meals you
-- no longer carry) - but it must not simply be deleted either, because the
-- meal may just be in the bank, a house chest or a mail attachment and come
-- back. So credits are PARKED, not removed:
--   * Reconcile (about once a minute, and after a bank/store window closes):
--     if you hold more active credits for an item than copies in your
--     BACKPACK, the surplus is parked (oldest first). If a copy later shows up
--     in the backpack and there are parked credits for it, they are restored.
--     The bank is never read, so this works whether or not its contents are
--     loaded.
--   * Selling food to an NPC merchant discards its credits outright
--     (Food.Discard), so a sold meal can't be "bought back" from a player.
--   * Parked credits are invisible to eating and the cap, and are shown in
--     the counter tooltip as "stored away".
local _lastShrinkMs = -1e9
local _reconcileWanted = true
local _tickCounter = 0

function Food.NoteInventoryShrink() _lastShrinkMs = GetGameTimeMilliseconds(); _reconcileWanted = true end
function Food.RequestReconcile() _reconcileWanted = true end

local function ScanBackpackMeals()
    local owned = {}
    local ok, size = pcall(GetBagSize, BAG_BACKPACK)
    if ok and size and size > 0 then
        for slot = 0, size - 1 do
            if HasItemInSlot(BAG_BACKPACK, slot) then
                local link = GetItemLink(BAG_BACKPACK, slot)
                if link and link ~= "" then
                    local itemType = GetItemLinkItemType(link)
                    local id
                    if itemType == ITEMTYPE_FOOD or itemType == ITEMTYPE_DRINK then
                        id = GetItemLinkItemId(link)
                    elseif itemType == ITEMTYPE_POTION and RN.GetPotionLedgerKey then
                        id = RN.GetPotionLedgerKey(link)   -- potions are tracked by id+quality+level
                    end
                    if id then
                        owned[id] = (owned[id] or 0) + (GetSlotStackSize(BAG_BACKPACK, slot) or 0)
                    end
                end
            end
        end
    end
    return owned
end

-- Flips up to n credits of itemId from (fromParked) to the opposite state,
-- oldest first, splitting a batch when only part of it moves. Returns how many
-- credits moved.
local function Transfer(batches, itemId, n, fromParked)
    local moved, i = 0, 1
    while i <= #batches and moved < n do
        local b = batches[i]
        if b.itemId == itemId and (b.parked and true or false) == fromParked and (b.count or 0) > 0 then
            local want = math.min(b.count, n - moved)
            if want < b.count then
                table.insert(batches, i, {
                    itemId = b.itemId, category = b.category, count = want,
                    source = b.source, time = b.time, parked = not fromParked,
                })
                b.count = b.count - want
                i = i + 1
            else
                b.parked = not fromParked
            end
            moved = moved + want
        end
        i = i + 1
    end
    return moved
end

local function DropEmptyBatches(batches)
    for i = #batches, 1, -1 do
        if (batches[i].count or 0) <= 0 then table.remove(batches, i) end
    end
end

-- Deletes up to n active credits of itemId (used when food is sold to an NPC).
function Food.Discard(sv, itemId, n)
    if not itemId or not n or n <= 0 then return 0 end
    local batches = Batches(sv)
    local removed = 0
    for _, b in ipairs(batches) do
        if b.itemId == itemId and not b.parked and removed < n then
            local cut = math.min(b.count or 0, n - removed)
            b.count = (b.count or 0) - cut
            removed = removed + cut
        end
    end
    DropEmptyBatches(batches)
    if removed > 0 and RN.StatusBars and RN.StatusBars.Refresh then RN.StatusBars.Refresh(sv) end
    return removed
end

-- Returns (parkedCount, restoredCount).
function Food.Reconcile(sv)
    local owned = ScanBackpackMeals()
    local batches = Batches(sv)

    local active, parked, ids = {}, {}, {}
    for _, b in ipairs(batches) do
        local t = b.parked and parked or active
        t[b.itemId] = (t[b.itemId] or 0) + (b.count or 0)
        ids[b.itemId] = true
    end

    local parkedN, restoredN = 0, 0
    for id in pairs(ids) do
        local have, act, par = owned[id] or 0, active[id] or 0, parked[id] or 0
        if act > have then
            parkedN = parkedN + Transfer(batches, id, act - have, false)
        elseif par > 0 and have > act then
            restoredN = restoredN + Transfer(batches, id, math.min(par, have - act), true)
        end
    end
    DropEmptyBatches(batches)

    if (parkedN > 0 or restoredN > 0) and Food.IsRuleActive(sv) and RN.Feedback and RN.Feedback.Notify then
        if parkedN > 0 then
            RN.Feedback.Notify(string.format("%d meal credit(s) set aside - that food is no longer in your bags.", parkedN), { chatOnly = true })
        end
        if restoredN > 0 then
            RN.Feedback.Notify(string.format("%d meal credit(s) restored - that food is back in your bags.", restoredN), { chatOnly = true })
        end
    end
    if (parkedN > 0 or restoredN > 0) and RN.StatusBars and RN.StatusBars.Refresh then
        RN.StatusBars.Refresh(sv)
    end
    return parkedN, restoredN
end

function Food.ResetCredits(sv)
    local batches = Batches(sv)
    for i = #batches, 1, -1 do table.remove(batches, i) end
    if sv.foodHeld then sv.foodHeld[CharKey()] = nil end
    if RN.StatusBars and RN.StatusBars.Refresh then RN.StatusBars.Refresh(sv) end
end

-- For item tooltips. Returns (category, state) or nil when the item is not
-- food/drink/potion (or the food rule doesn't apply to this character):
--   state "usable"  - valid credit AND a held slot: eating/drinking it counts
--   state "held"    - valid, but no held meals/potions left right now
--   state "invalid" - no crafted/bought credit for this item
function Food.GetItemStatus(sv, link)
    if not link or link == "" then return nil end
    local itemType = GetItemLinkItemType(link)
    local category, id
    if itemType == ITEMTYPE_FOOD then
        category, id = "food", GetItemLinkItemId(link)
    elseif itemType == ITEMTYPE_DRINK then
        category, id = "drink", GetItemLinkItemId(link)
    elseif itemType == ITEMTYPE_POTION and RN.GetPotionLedgerKey then
        category, id = "potion", RN.GetPotionLedgerKey(link)
    else
        return nil
    end
    if category ~= "potion" and not Food.IsRuleActive(sv) then return nil end

    local stock = 0
    for _, b in ipairs(Batches(sv)) do
        if b.itemId == id and not b.parked then stock = stock + (b.count or 0) end
    end
    if stock <= 0 then return category, "invalid" end
    if Food.GetHeld(sv, category) <= 0 then return category, "held" end
    return category, "usable"
end

-- Which backpack slots are worth highlighting / sorting first (0.31.0).
-- GetItemStatus above is per ITEM TYPE ("a credit exists and held > 0"), so
-- every stack of that item - and every copy beyond what your held meals can
-- cover - looked usable. This hands the held meals out stack by stack instead:
-- per category (food / drink / potion) it has `held` meals to give and each
-- item id has as many valid credits as you own; stacks are served biggest
-- first (then by slot), each using up min(stack size, credits left, held
-- left). A stack that gets any of that is "usable"; the rest are not, because
-- eating them would restore nothing. Cached per frame (a list refresh asks
-- about many slots in the same frame).
-- That strict mode is the setting highlightLimitToHeld (default OFF). With it
-- off (default), a stack is usable when ANY copy of it would restore something
-- if eaten now: its item has a valid credit and its category has held > 0.
-- So with 3 drinks and held 3/3, a 4th drink is highlighted too (eaten first,
-- it would restore), even though only 3 of the 4 can restore in total.
local _usableCache, _usableStamp = nil, nil

function Food.GetUsableSlots(sv)
    local stamp = GetFrameTimeMilliseconds and GetFrameTimeMilliseconds() or 0
    if _usableCache and _usableStamp == stamp then return _usableCache end
    local result = {}
    _usableCache, _usableStamp = result, stamp

    local ruleActive = Food.IsRuleActive(sv)
    local allow = {
        food   = Food.GetHeld(sv, "food"),
        drink  = Food.GetHeld(sv, "drink"),
        potion = Food.GetHeld(sv, "potion"),
    }
    local credit = {}
    for _, b in ipairs(Batches(sv)) do
        if not b.parked then credit[b.itemId] = (credit[b.itemId] or 0) + (b.count or 0) end
    end

    local stacks = {}
    local okSize, size = pcall(GetBagSize, BAG_BACKPACK)
    if okSize and size and size > 0 then
        for slot = 0, size - 1 do
            if HasItemInSlot(BAG_BACKPACK, slot) then
                local link = GetItemLink(BAG_BACKPACK, slot)
                if link and link ~= "" then
                    local itemType = GetItemLinkItemType(link)
                    local category, id
                    if itemType == ITEMTYPE_FOOD then
                        category, id = "food", GetItemLinkItemId(link)
                    elseif itemType == ITEMTYPE_DRINK then
                        category, id = "drink", GetItemLinkItemId(link)
                    elseif itemType == ITEMTYPE_POTION and RN.GetPotionLedgerKey then
                        category, id = "potion", RN.GetPotionLedgerKey(link)
                    end
                    if category and (category == "potion" or ruleActive) then
                        stacks[#stacks + 1] = { slot = slot, category = category, id = id,
                                                count = GetSlotStackSize(BAG_BACKPACK, slot) or 1 }
                    end
                end
            end
        end
    end
    table.sort(stacks, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return a.slot < b.slot
    end)

    local strict = sv.settings.highlightLimitToHeld == true
    for _, s in ipairs(stacks) do
        local have = credit[s.id] or 0
        local room = allow[s.category] or 0
        if have > 0 and room > 0 then
            result[BAG_BACKPACK .. ":" .. s.slot] = true
            if strict then
                local used = math.min(s.count, have, room)
                credit[s.id] = have - used
                allow[s.category] = room - used
            end
        end
    end
    return result
end

function Food.IsSlotUsable(sv, bagId, slotIndex)
    return Food.GetUsableSlots(sv)[tostring(bagId) .. ":" .. tostring(slotIndex)] == true
end

-- Human-readable dump for /survival debug credits.
function Food.DebugDump(sv)
    local lines = {}
    local owned = ScanBackpackMeals()
    local now = GetTimeStamp()
    local cap = Food.GetCap(sv)
    table.insert(lines, string.format("cap %s (flat), rule active: %s",
        tostring(cap), tostring(Food.IsRuleActive(sv))))
    table.insert(lines, string.format("held: food %d, drink %d, potion %d",
        Food.GetHeld(sv, "food"), Food.GetHeld(sv, "drink"), Food.GetHeld(sv, "potion")))
    local batches = Batches(sv)
    if #batches == 0 then table.insert(lines, "no credit batches") end
    for _, b in ipairs(batches) do
        table.insert(lines, string.format("  item %s: %d x %s credit(s), %s, age %s%s", tostring(b.itemId), b.count or 0,
            b.category or "?", b.source or "?", Food.FormatDuration(now - (b.time or now)), b.parked and ", PARKED" or ""))
    end
    for id, n in pairs(owned) do
        table.insert(lines, string.format("  in backpack: item %s x%d", tostring(id), n))
    end
    return lines
end

EVENT_MANAGER:RegisterForEvent("SurvivalMode_FoodBankClose", EVENT_CLOSE_BANK, Food.RequestReconcile)
EVENT_MANAGER:RegisterForEvent("SurvivalMode_FoodStoreClose", EVENT_CLOSE_STORE, Food.RequestReconcile)
EVENT_MANAGER:RegisterForEvent("SurvivalMode_FoodActivated", EVENT_PLAYER_ACTIVATED, Food.RequestReconcile)

-- ── Restore strength, fullness, digestion ───────────────────────────────────
local function Pool(sv, need)
    return (sv.digestion and sv.digestion[need]) or 0
end

-- Quality multiplier for an item link (0.26.0). Quality ids from
-- RN.GetItemQuality0to4: 0 white, 1 green, 2 blue, 3 purple, 4 gold. Returns 1
-- (no change) when scaling is off or there is no link, e.g. a harvest.
local QUALITY_KEYS = { [0] = "white", [1] = "green", [2] = "blue", [3] = "purple", [4] = "gold" }
local QUALITY_DEFAULTS = { white = 0.6, green = 0.8, blue = 1.0, purple = 1.15, gold = 1.25 }

function Food.QualityMultiplier(sv, itemLink)
    local s = sv.settings
    if s.foodScalingEnabled == false or not itemLink or itemLink == "" then return 1 end
    local quality = (RN.GetItemQuality0to4 and RN.GetItemQuality0to4(itemLink)) or 2
    local key = QUALITY_KEYS[math.max(0, math.min(4, quality))] or "blue"
    local mults = s.foodQualityMultipliers
    return (mults and mults[key]) or QUALITY_DEFAULTS[key]
end

-- need: "hunger" | "thirst". Returns (amount, wasFull).
function Food.ComputeRestore(sv, need, baseAmount, itemLink)
    local s = sv.settings
    local amount = baseAmount

    if s.foodScalingEnabled ~= false and itemLink and itemLink ~= "" then
        amount = amount * Food.QualityMultiplier(sv, itemLink)

        local foodEff = math.max(1, RN.EffectiveLevel(GetItemLinkRequiredLevel(itemLink),
                                                      GetItemLinkRequiredChampionPoints(itemLink)))
        local playerEff = math.max(1, RN.EffectiveLevel(GetUnitLevel("player"), GetUnitChampionPoints("player")))
        local floor = (s.foodMinEffectivenessPercent or 25) / 100
        amount = amount * math.max(floor, math.min(1, foodEff / playerEff))
    end

    local effective = sv.needs[need] + Pool(sv, need)
    local wasFull = false
    if effective >= (s.fullnessThresholdPercent or 70) then
        amount = amount * (s.fullnessEfficiencyPercent or 25) / 100
        wasFull = true
    end

    amount = math.max(0, math.min(amount, 100 - effective))
    return amount, wasFull
end

-- Adds the restore: instantly, or into the digestion pool.
function Food.Apply(sv, need, amount)
    if not amount or amount <= 0 then return end
    local minutes = sv.settings.digestionMinutes
    if minutes == nil then minutes = 3 end
    if minutes <= 0 then
        sv.needs[need] = Clamp(sv.needs[need] + amount)
        RN.Feedback.CheckBandTransition(sv, need, sv.needs[need])
    else
        sv.digestion = sv.digestion or { hunger = 0, thirst = 0 }
        sv.digestion[need] = (sv.digestion[need] or 0) + amount
        Food.lastMealMs = GetGameTimeMilliseconds()
        if RN.StatusBars and RN.StatusBars.Refresh then RN.StatusBars.Refresh(sv) end
    end
end

-- Called every tick: releases digested points at a fixed rate (a normal meal
-- takes `digestionMinutes` to absorb; stacked meals queue up behind it) and
-- keeps credits in step with the food you carry.
function Food.Tick(sv, tickSeconds)
    local minutes = sv.settings.digestionMinutes
    if minutes == nil then minutes = 3 end

    local bases = { hunger = sv.settings.restoreAmounts.food, thirst = sv.settings.restoreAmounts.drink }
    for need, base in pairs(bases) do
        local pool = Pool(sv, need)
        if pool > 0 then
            local give = pool
            if minutes > 0 then
                give = math.min(pool, (base / (minutes * 60)) * tickSeconds)
            end
            sv.needs[need] = Clamp(sv.needs[need] + give)
            sv.digestion[need] = pool - give
        end
    end

    -- Reconcile credits with owned items: once a minute, and soon after a
    -- bank/store window closes. Skipped right after an item left a stack so a
    -- meal that was just eaten can still claim its credit first.
    _tickCounter = _tickCounter + 1
    if (_reconcileWanted or _tickCounter % 12 == 0)
        and not RN.IsTradeWindowOpen()
        and (GetGameTimeMilliseconds() - _lastShrinkMs) > 3000 then
        _reconcileWanted = false
        Food.Reconcile(sv)
    end
end
