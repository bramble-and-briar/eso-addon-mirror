-- Fury's Tank Toolset - Qualification Card page 2: Tank stats (2026.12.10.01, .02)
-- The card says you passed. Page 2 says how: what other tanks need to judge your setup or copy it.
--   Held the boss: damage taken, blocked hits, healing in, shields, taunts cast, biggest hit, stuns
--   Resources: stamina, magicka and ultimate gained and spent per second
--   Defense: your stats, averaged while the clock ran, and the most they reached
--   Kept up by you: taunt uptime per taunt skill, then every buff and debuff of yours the card judged
--   Skills (both bars, casts, time on each bar), gear (set, trait, enchant), slotted champion stars,
--   class, race, attributes, mundus, food and potion
-- Everything is collected only while a test runs (from the clock start to the pass) and stored with
-- the card. Nothing here runs outside a test. The idea comes from Combat Metrics by Solinur; written
-- from scratch.

local TT = FurysTankTools
local Q = TT.Qualify

local NAME = "FurysTankTools_QStats"
local CAST_TO_TAUNT_MS = 2000    -- a taunt that lands this soon after a skill press came from that skill
local LFDB = LibFoodDrinkBuff

local T
local st                          -- the stats being collected (nil when no test runs)
local lastCast, lastCastAt        -- your last skill press (also before the clock starts)

local function Plain(name) return TT.PlainName(name) end

------------------------------------------------------------------------------
-- What you wear and slot (read once, when the clock starts)
------------------------------------------------------------------------------
local BODY = {
    EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2,
}
local BARS = {
    { label = GetString(FURYSTANKTOOLS_FRONT), slots = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND } },
    { label = GetString(FURYSTANKTOOLS_BACK), slots = { EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF } },
}

local function ItemParts(link)
    local hasSet, setName = GetItemLinkSetInfo(link, false)
    local set = hasSet and Plain(setName) or zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(link))
    local trait = GetString("SI_ITEMTRAITTYPE", GetItemLinkTraitInfo(link))
    local hasEnchant, header = GetItemLinkEnchantInfo(link)
    local enchant = hasEnchant and string.gsub(Plain(header), " Enchantment$", "") or "-"
    -- 2026.12.10.04 (Albert): armor weight too ("" for jewelry and weapons)
    local armor = GetItemLinkArmorType(link)
    local weight = ""
    if armor ~= ARMORTYPE_NONE then weight = GetString("SI_ARMORTYPE", armor) end
    return set, trait, enchant, weight
end

-- Rows of the gear table. Body pieces with the same set, weight, trait and enchant share one row;
-- each weapon has its own row (2026.12.10.04).
local function ReadGear()
    local rows, byKey = {}, {}
    for _, slot in ipairs(BODY) do
        local link = GetItemLink(BAG_WORN, slot)
        if link ~= "" then
            local set, trait, enchant, weight = ItemParts(link)
            local key = table.concat({ set, weight, trait, enchant }, "\t")
            local row = byKey[key]
            if row then
                row.slots = row.slots .. ", " .. GetString("SI_EQUIPSLOT", slot)
                row.n = row.n + 1
            else
                row = { slots = GetString("SI_EQUIPSLOT", slot), set = set, weight = weight, trait = trait, enchant = enchant, n = 1 }
                byKey[key] = row
                rows[#rows + 1] = row
            end
        end
    end
    for _, bar in ipairs(BARS) do
        for _, slot in ipairs(bar.slots) do
            local link = GetItemLink(BAG_WORN, slot)
            if link ~= "" then
                local set, trait, enchant, weight = ItemParts(link)
                rows[#rows + 1] = { slots = bar.label .. ": " .. GetString("SI_WEAPONTYPE", GetItemLinkWeaponType(link)),
                                    set = set, weight = weight, trait = trait, enchant = enchant, n = 1 }
            end
        end
    end
    return rows
end

local function SkillName(slot, bar)
    local name = Plain(GetSlotName(slot, bar))
    return name ~= "" and name or nil
end

local function ReadBars()
    local bars = {}
    for index, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        local list = {}
        for slot = 3, 8 do list[#list + 1] = SkillName(slot, bar) or "-" end
        bars[index] = list
    end
    return bars
end

-- Your 12 slotted champion stars, by tree, in the game's order.
local function ReadStars()
    local trees, byName = {}, {}
    local first, last = GetAssignableChampionBarStartAndEndSlots()
    for slot = first, last do
        local id = GetSlotBoundId(slot, HOTBAR_CATEGORY_CHAMPION)
        local discipline = GetRequiredChampionDisciplineIdForSlot(slot, HOTBAR_CATEGORY_CHAMPION)
        local treeName = discipline and zo_strformat(SI_CHAMPION_CONSTELLATION_NAME_FORMAT, GetChampionDisciplineName(discipline)) or "?"
        local tree = byName[treeName]
        if not tree then
            -- world = the Craft tree (riding, gathering): left out of the Discord post
            tree = { name = treeName, stars = {}, world = discipline ~= nil and GetChampionDisciplineType(discipline) == CHAMPION_DISCIPLINE_TYPE_WORLD }
            byName[treeName] = tree
            trees[#trees + 1] = tree
        end
        if id and id ~= 0 then
            tree.stars[#tree.stars + 1] = zo_strformat(SI_CHAMPION_STAR_NAME, GetChampionSkillName(id))
        else
            tree.stars[#tree.stars + 1] = "-"
        end
    end
    return trees
end

-- Mundus by the game's English buff name ("Boon: The Lord"); food by LibFoodDrinkBuff.
local function ReadSetup()
    local setup = {
        class = zo_strformat(SI_CLASS_NAME, GetUnitClass("player")),
        race = zo_strformat(SI_RACE_NAME, GetUnitRace("player")),
        cp = GetPlayerChampionPointsEarned(),
        health = GetAttributeSpentPoints(ATTRIBUTE_HEALTH),
        magicka = GetAttributeSpentPoints(ATTRIBUTE_MAGICKA),
        stamina = GetAttributeSpentPoints(ATTRIBUTE_STAMINA),
    }
    local mundus = {}
    for index = 1, GetNumBuffs("player") do
        local name = Plain(GetUnitBuffInfo("player", index))
        local boon = string.match(name, "^Boon: (.+)$")
        if boon then mundus[#mundus + 1] = boon end
    end
    setup.mundus = #mundus > 0 and table.concat(mundus, ", ") or GetString(FURYSTANKTOOLS_NONE)
    local _, _, _, foodName = LFDB:GetFoodBuffInfos("player")
    setup.food = (foodName and foodName ~= "") and foodName or GetString(FURYSTANKTOOLS_NONE)
    local potion = GetSlotItemLink(GetCurrentQuickslot(), HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
    setup.potion = (potion and potion ~= "") and zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(potion)) or GetString(FURYSTANKTOOLS_NONE)
    return setup
end

------------------------------------------------------------------------------
-- Collecting while the clock runs
------------------------------------------------------------------------------
local DAMAGE = {
    [ACTION_RESULT_DAMAGE] = true, [ACTION_RESULT_CRITICAL_DAMAGE] = true, [ACTION_RESULT_BLOCKED_DAMAGE] = true,
}
local DOT = { [ACTION_RESULT_DOT_TICK] = true, [ACTION_RESULT_DOT_TICK_CRITICAL] = true }
local HEAL = {
    [ACTION_RESULT_HEAL] = true, [ACTION_RESULT_CRITICAL_HEAL] = true,
    [ACTION_RESULT_HOT_TICK] = true, [ACTION_RESULT_HOT_TICK_CRITICAL] = true,
}
-- 2026.12.17.03 (ESOUI review): one listener per result, filtered by the game.
local HIT_RESULTS = {
    ACTION_RESULT_HEAL, ACTION_RESULT_CRITICAL_HEAL, ACTION_RESULT_HOT_TICK, ACTION_RESULT_HOT_TICK_CRITICAL,
    ACTION_RESULT_DAMAGE_SHIELDED,
    ACTION_RESULT_DAMAGE, ACTION_RESULT_CRITICAL_DAMAGE, ACTION_RESULT_BLOCKED_DAMAGE,
    ACTION_RESULT_DOT_TICK, ACTION_RESULT_DOT_TICK_CRITICAL,
}
local POWERS = { POWERTYPE_STAMINA, POWERTYPE_MAGICKA, POWERTYPE_ULTIMATE }
local STATS = { "health", "stamina", "magicka", "physical", "spell", "critResist", "block", "blockCost", "regen", "mitigation" }

local function OnHitOnYou(_, result, isError, abilityName, _, _, _, _, _, _, hitValue)
    if isError or not st or hitValue <= 0 then return end
    if HEAL[result] then
        st.heal = st.heal + hitValue
    elseif result == ACTION_RESULT_DAMAGE_SHIELDED then
        st.shield = st.shield + hitValue
    elseif DAMAGE[result] or DOT[result] then
        st.damage = st.damage + hitValue
        if DAMAGE[result] then
            st.hits = st.hits + 1
            if result == ACTION_RESULT_BLOCKED_DAMAGE then st.blocked = st.blocked + 1 end
            if hitValue > st.biggest then
                st.biggest = hitValue
                st.biggestName = Plain(abilityName)
                st.biggestBlocked = result == ACTION_RESULT_BLOCKED_DAMAGE
            end
        end
    end
end

local function OnPower(_, unitTag, _, powerType, value)
    if not st or unitTag ~= "player" then return end
    local p = st.power[powerType]
    if not p then return end
    if IsUnitDead("player") then p.last = nil return end
    if p.last then
        local change = value - p.last
        if change < 0 then p.spent = p.spent - change else p.gained = p.gained + change end
    end
    p.last = value
end

local function OnStunned(_, isStunned)
    if st and isStunned then st.stuns = st.stuns + 1 end
end

local function OnSlotUsed(_, slotNum)
    if slotNum < 3 or slotNum > 8 then return end
    local name = SkillName(slotNum)
    if not name then return end
    lastCast, lastCastAt = name, GetFrameTimeMilliseconds()
    if st then st.casts[name] = (st.casts[name] or 0) + 1 end
end

-- Test started (before the clock): only your skill presses, so the taunt that starts the clock
-- knows its skill.
function Q.StatsArm()
    lastCast, lastCastAt = nil, nil
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOT_ABILITY_USED, OnSlotUsed)
end

-- The clock started.
function Q.StatsBegin(now)
    st = {
        startMs = now, lastTick = now, damage = 0, hits = 0, blocked = 0, heal = 0, shield = 0,
        biggest = 0, stuns = 0, taunts = 0, tauntBy = {}, tauntSkill = nil, tauntStart = nil,
        casts = {}, barMs = { 0, 0 }, samples = 0, sum = {}, most = {}, power = {},
        gear = ReadGear(), bars = ReadBars(), stars = ReadStars(), setup = ReadSetup(),
    }
    for _, key in ipairs(STATS) do st.sum[key], st.most[key] = 0, 0 end
    for _, powerType in ipairs(POWERS) do st.power[powerType] = { spent = 0, gained = 0 } end
    for index, result in ipairs(HIT_RESULTS) do
        local name = NAME .. "Hit" .. index
        EVENT_MANAGER:RegisterForEvent(name, EVENT_COMBAT_EVENT, OnHitOnYou)
        EVENT_MANAGER:AddFilterForEvent(name, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result,
            REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    end
    for _, powerType in ipairs(POWERS) do
        local name = NAME .. "Power" .. powerType
        EVENT_MANAGER:RegisterForEvent(name, EVENT_POWER_UPDATE, OnPower)
        EVENT_MANAGER:AddFilterForEvent(name, EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG, "player",
            REGISTER_FILTER_POWER_TYPE, powerType)
    end
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_STUNNED_STATE_CHANGED, OnStunned)
end

-- When your taunt on the boss began, or nil when it is down. A new start time is a new taunt.
local function MyTauntStart(tag, taunt)
    local latest
    for index = 1, GetNumBuffs(tag) do
        local _, started, _, _, _, _, _, _, _, _, abilityId, _, byMe = GetUnitBuffInfo(tag, index)
        if byMe and taunt[abilityId] and (not latest or started > latest) then latest = started end
    end
    return latest
end

-- Every check (a tenth of a second): bar time and taunt time per skill.
function Q.StatsTick(now, tag, taunt)
    if not st then return end
    local dt = now - st.lastTick
    st.lastTick = now
    local pair = GetActiveWeaponPairInfo()
    if pair == ACTIVE_WEAPON_PAIR_BACKUP then st.barMs[2] = st.barMs[2] + dt else st.barMs[1] = st.barMs[1] + dt end
    local started = MyTauntStart(tag, taunt)
    if not started then return end
    if started ~= st.tauntStart then
        st.tauntStart = started
        st.taunts = st.taunts + 1
        st.tauntSkill = (lastCast and now - lastCastAt <= CAST_TO_TAUNT_MS) and lastCast or GetString(FURYSTANKTOOLS_OTHER_SKILL)
    end
    local skill = st.tauntSkill
    st.tauntBy[skill] = (st.tauntBy[skill] or 0) + dt
end

-- Every half second: your stats.
function Q.StatsSample()
    if not st then return end
    local s = TT.ReadStats()
    local values = {
        health = s.health, stamina = s.stamina, magicka = s.magicka, physical = s.physical, spell = s.spell,
        critResist = s.critResist, block = s.block, blockCost = s.blockCost,
        regen = GetPlayerStat(STAT_HEALTH_REGEN_COMBAT), mitigation = TT.Mitigation().physOpen * 100,
    }
    st.samples = st.samples + 1
    for _, key in ipairs(STATS) do
        local v = values[key] or 0
        st.sum[key] = st.sum[key] + v
        if v > st.most[key] then st.most[key] = v end
    end
end

function Q.StatsStop()
    st = nil
    lastCast, lastCastAt = nil, nil
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ACTION_SLOT_ABILITY_USED)
    for index in ipairs(HIT_RESULTS) do
        EVENT_MANAGER:UnregisterForEvent(NAME .. "Hit" .. index, EVENT_COMBAT_EVENT)
    end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_STUNNED_STATE_CHANGED)
    for _, powerType in ipairs(POWERS) do
        EVENT_MANAGER:UnregisterForEvent(NAME .. "Power" .. powerType, EVENT_POWER_UPDATE)
    end
end

-- At the pass: the numbers the card keeps (call before StatsStop).
function Q.StatsFinish(spanMs)
    if not st then return nil end
    local secs = math.max(spanMs / 1000, 1)
    local out = {
        seconds = secs, damage = st.damage, hits = st.hits, blocked = st.blocked, heal = st.heal, shield = st.shield,
        biggest = st.biggest, biggestName = st.biggestName, biggestBlocked = st.biggestBlocked,
        stuns = st.stuns, taunts = st.taunts, gear = st.gear, stars = st.stars, setup = st.setup,
        avg = {}, most = {}, power = {}, taunt = {}, bars = {},
    }
    for _, key in ipairs(STATS) do
        out.avg[key] = st.samples > 0 and st.sum[key] / st.samples or 0
        out.most[key] = st.most[key]
    end
    for _, powerType in ipairs(POWERS) do
        local p = st.power[powerType]
        out.power[#out.power + 1] = { kind = powerType, gained = p.gained / secs, spent = p.spent / secs }
    end
    for skill, ms in pairs(st.tauntBy) do
        out.taunt[#out.taunt + 1] = { name = skill, pct = math.min(ms / spanMs, 1) }
    end
    table.sort(out.taunt, function(a, b) return a.pct > b.pct end)
    local barTotal = math.max(st.barMs[1] + st.barMs[2], 1)
    for index = 1, 2 do
        local skills = {}
        for slot, name in ipairs(st.bars[index]) do
            skills[slot] = { name = name, casts = name ~= "-" and (st.casts[name] or 0) or nil }
        end
        out.bars[index] = { share = st.barMs[index] / barTotal, skills = skills }
    end
    return out
end

------------------------------------------------------------------------------
-- Page 2: the window
------------------------------------------------------------------------------
local W, H = 1100, 920
local COL = { 40, 390, 740 }      -- left edges of the three top columns
local COLW = 320
local ROW = 21

local win, pool, used = nil, {}, 0
local function Num(n) return ZO_CommaDelimitNumber(math.floor((n or 0) + 0.5)) end
local function Short(n)
    if n >= 1000000 then return string.format("%.1fM", n / 1000000) end
    if n >= 10000 then return string.format("%dk", math.floor(n / 1000 + 0.5)) end
    return Num(n)
end
local function Pct(p) return string.format("%.1f%%", (p or 0) * 100) end
local function Pct0(p) return string.format("%d%%", math.floor((p or 0) + 0.5)) end

local function Text(x, y, w, text, color, align, font)
    used = used + 1
    local label = pool[used]
    if not label then
        label = WINDOW_MANAGER:CreateControl(NAME .. "L" .. used, win, CT_LABEL)
        label:SetMaxLineCount(1)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        pool[used] = label
    end
    label:SetFont(TT.Theme.Font(font or "$(ANTIQUE_FONT)|16|soft-shadow-thin"))
    label:SetColor((color or T.TEXT):UnpackRGBA())
    label:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    label:SetDimensions(w, ROW)
    label:ClearAnchors()
    label:SetAnchor(TOPLEFT, win, TOPLEFT, x, y)
    label:SetText(text or "")
    label:SetHidden(false)
    return label
end

local function Head(x, y, w, text, note)
    Text(x, y, w, text, T.BLUE, TEXT_ALIGN_LEFT, T.FONT_HEADER)
    if note then Text(x, y + 3, w, note, T.SUB, TEXT_ALIGN_RIGHT, "$(ANTIQUE_FONT)|14|soft-shadow-thin") end
    return y + 28
end

-- A row: a name on the left, then right-aligned columns of the given widths.
local function Row(x, y, w, name, cells, widths, color)
    local right = 0
    for _, cw in ipairs(widths) do right = right + cw end
    Text(x, y, w - right, name, color or T.TEXT)
    local cx = x + w - right
    for i, cell in ipairs(cells) do
        Text(cx, y, widths[i], cell, color or T.TEXT, TEXT_ALIGN_RIGHT)
        cx = cx + widths[i]
    end
    return y + ROW
end

local function Build()
    if win then return end
    win = WINDOW_MANAGER:CreateTopLevelWindow(NAME)
    win:SetDimensions(W, H)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    SCENE_MANAGER:RegisterTopLevel(win, false)
    T.SoftBack(win)
    T.KeepOnTop(win)
    local close = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Close", win, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -24, 24)
    close:SetHandler("OnClicked", function() SCENE_MANAGER:HideTopLevel(win) end)
    T.CloseTip(close)
    win.tab1 = T.Button(NAME .. "Tab1", win, GetString(FURYSTANKTOOLS_N1_CARD), function() Q.ShowPage(1) end, GetString(FURYSTANKTOOLS_PAGE_1_THE_QUALIFICATION_CARD))
    win.tab1:SetDimensions(110, 30)
    win.tab1:SetAnchor(TOPLEFT, win, TOPLEFT, 36, 26)
    win.tab2 = T.Button(NAME .. "Tab2", win, GetString(FURYSTANKTOOLS_N2_STATS), function() end, GetString(FURYSTANKTOOLS_PAGE_2_YOUR_TANK_STATS_FROM_2))
    win.tab2:SetDimensions(110, 30)
    win.tab2:SetAnchor(LEFT, win.tab1, RIGHT, 8, 0)
    win.tab2:SetEnabled(false)
    win.title = WINDOW_MANAGER:CreateControl(NAME .. "Title", win, CT_LABEL)
    win.title:SetFont(TT.Theme.Font("$(ANTIQUE_FONT)|30|soft-shadow-thick"))
    win.title:SetColor(T.TEXT:UnpackRGBA())
    win.title:SetAnchor(TOP, win, TOP, 0, 22)
    win.title:SetText(GetString(FURYSTANKTOOLS_TANK_STATS))
    win.copy = T.Button(NAME .. "Copy", win, GetString(FURYSTANKTOOLS_COPY_FOR_DISCORD), function() Q.CopyDiscord(win.card) end,
        GetString(FURYSTANKTOOLS_OPENS_ONE_DISCORD_POST_THAT_SUMS_2), "main")
    win.copy:SetDimensions(170, 30)
    win.copy:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -180, -24)
    win.done = T.Button(NAME .. "Done", win, GetString(SI_DIALOG_CLOSE), function() SCENE_MANAGER:HideTopLevel(win) end,
        GetString(FURYSTANKTOOLS_CLOSES_THE_CARD_FTANK_CARD_OPENS))
    win.done:SetDimensions(130, 30)
    win.done:SetAnchor(LEFT, win.copy, RIGHT, 12, 0)
end

local function DrawHeld(card, s, x, y)
    y = Head(x, y, COLW, GetString(FURYSTANKTOOLS_HELD_THE_BOSS), GetString(FURYSTANKTOOLS_TOTAL_PER_SECOND))
    local secs = s.seconds
    -- 2026.12.10.02 (Albert): the card's taunt uptime here too
    local taunt = (card.permille or 0) >= 1000 and "100%" or string.format("%.1f%%", (card.permille or 0) / 10)
    y = Row(x, y, COLW, GetString(FURYSTANKTOOLS_TAUNT_UP), { taunt, "" }, { 80, 80 })
    -- 2026.12.10.03 (Albert): all the taunt lines together here: uptime per taunt skill, then casts
    for _, t in ipairs(s.taunt) do
        y = Row(x, y, COLW, "  " .. t.name, { Pct(t.pct), "" }, { 80, 80 }, T.SUB)
    end
    y = Row(x, y, COLW, GetString(FURYSTANKTOOLS_TAUNTS_CAST), { tostring(s.taunts), s.taunts > 0 and string.format(GetString(FURYSTANKTOOLS_EVERY_S), secs / s.taunts) or "-" }, { 80, 100 })
    y = Row(x, y, COLW, GetString(FURYSTANKTOOLS_DAMAGE_TAKEN), { Short(s.damage), Num(s.damage / secs) }, { 80, 80 })
    y = Row(x, y, COLW, GetString(FURYSTANKTOOLS_HITS_BLOCKED), { s.hits > 0 and Pct(s.blocked / s.hits) or "-", string.format("%d of %d", s.blocked, s.hits) }, { 80, 80 })
    y = Row(x, y, COLW, GetString(FURYSTANKTOOLS_HEALING_IN), { Short(s.heal), Num(s.heal / secs) }, { 80, 80 })
    y = Row(x, y, COLW, GetString(FURYSTANKTOOLS_SHIELDED), { Short(s.shield), Num(s.shield / secs) }, { 80, 80 })
    if s.biggest > 0 then
        y = Row(x, y, COLW, GetString(FURYSTANKTOOLS_BIGGEST_HIT), { Num(s.biggest), s.biggestBlocked and (GetString(FURYSTANKTOOLS_BLOCKED_2)) or GetString(FURYSTANKTOOLS_NOT_BLOCKED) }, { 80, 100 })
        y = Row(x, y, COLW, "  " .. (s.biggestName or ""), {}, {}, T.SUB)
    end
    y = Row(x, y, COLW, GetString(FURYSTANKTOOLS_STUNNED), { tostring(s.stuns) }, { 80 })
    y = Row(x, y, COLW, GetString(FURYSTANKTOOLS_DEATHS_2), { "0" }, { 80 })
    y = Head(x, y + 10, COLW, GetString(FURYSTANKTOOLS_RESOURCES), GetString(FURYSTANKTOOLS_GAINED_SPENT_PER_SECOND))
    local names = { [POWERTYPE_STAMINA] = GetString(SI_ATTRIBUTES3), [POWERTYPE_MAGICKA] = GetString(SI_ATTRIBUTES2), [POWERTYPE_ULTIMATE] = GetString(SI_COMBATMECHANICFLAGS8) }
    for _, p in ipairs(s.power) do
        local fmt = p.kind == POWERTYPE_ULTIMATE and function(v) return string.format("%.1f", v) end or Num
        y = Row(x, y, COLW, names[p.kind], { fmt(p.gained), fmt(p.spent) }, { 80, 80 })
    end
    return y
end

local CAP = 33000                 -- resistance for the 50% cap against PvE mobs (they have 100 penetration)

local function DrawDefense(s, x, y)
    y = Head(x, y, COLW, GetString(FURYSTANKTOOLS_DEFENSE), GetString(FURYSTANKTOOLS_IN_FIGHT_MOST))
    local a, m = s.avg, s.most
    local function Res(v) return v >= CAP and string.format(GetString(FURYSTANKTOOLS_VALUE_CAP), Num(v)) or Num(v) end
    y = Row(x, y, COLW, GetString(FURYSTANKTOOLS_MAX_HEALTH), { Num(a.health), Num(m.health) }, { 95, 75 })
    y = Row(x, y, COLW, GetString(FURYSTANKTOOLS_MAX_STAMINA), { Num(a.stamina), Num(m.stamina) }, { 95, 75 })
    y = Row(x, y, COLW, GetString(FURYSTANKTOOLS_MAX_MAGICKA), { Num(a.magicka), Num(m.magicka) }, { 95, 75 })
    y = Row(x, y, COLW, GetString(FURYSTANKTOOLS_PHYSICAL_RESIST), { Res(a.physical), Num(m.physical) }, { 95, 75 })
    y = Row(x, y, COLW, GetString(FURYSTANKTOOLS_SPELL_RESIST), { Res(a.spell), Num(m.spell) }, { 95, 75 })
    y = Row(x, y, COLW, GetString(FURYSTANKTOOLS_CRITICAL_RESIST), { Num(a.critResist), Num(m.critResist) }, { 95, 75 })
    y = Row(x, y, COLW, GetString(FURYSTANKTOOLS_BLOCK_MITIGATION), { Pct0(a.block), Pct0(m.block) }, { 95, 75 })
    y = Row(x, y, COLW, GetString(FURYSTANKTOOLS_BLOCK_COST), { Num(a.blockCost), Num(m.blockCost) }, { 95, 75 })
    y = Row(x, y, COLW, GetString(FURYSTANKTOOLS_HEALTH_RECOVERY), { Num(a.regen), Num(m.regen) }, { 95, 75 })
    y = Row(x, y, COLW, GetString(FURYSTANKTOOLS_HIT_STOPPED), { Pct0(a.mitigation), Pct0(m.mitigation) }, { 95, 75 })
    Text(x, y + 2, COLW, GetString(FURYSTANKTOOLS_CAP_AT_THE_50_RESIST_CAP), T.MUTED, TEXT_ALIGN_LEFT, "$(ANTIQUE_FONT)|14|soft-shadow-thin")
    return y + ROW
end

local function DrawSetup(s, x, y)
    y = Head(x, y + 10, COLW, GetString(FURYSTANKTOOLS_SETUP))
    local u = s.setup
    y = Row(x, y, COLW, u.class .. ", " .. u.race, { string.format(GetString(FURYSTANKTOOLS_CP_VALUE), Num(u.cp)) }, { 90 })
    y = Row(x, y, COLW, GetString(SI_STATS_ATTRIBUTES), { string.format(GetString(FURYSTANKTOOLS_HEALTH_MAGICKA_STAMINA), u.health, u.magicka, u.stamina) }, { 230 })
    y = Row(x, y, COLW, GetString(SI_STATS_MUNDUS_TITLE), { u.mundus }, { 230 })
    y = Row(x, y, COLW, GetString(SI_ITEMTYPE4), { u.food }, { 230 })
    y = Row(x, y, COLW, GetString(FURYSTANKTOOLS_POTION_SLOTTED), { u.potion }, { 200 })
    return y
end

local function KeptColor(pct)
    if pct >= 0.8 then return T.TEXT end
    if pct >= 0.5 then return T.SUB end
    return T.MUTED
end

local function DrawKept(card, s, x, y)
    y = Head(x, y, COLW, GetString(FURYSTANKTOOLS_KEPT_UP_BY_YOU), GetString(FURYSTANKTOOLS_UPTIME))
    local anySet, shown = false, 0
    for _, e in ipairs(card.effects or {}) do
        shown = shown + 1
        if shown > 14 then break end
        if e.isSet then anySet = true end
        y = Row(x, y, COLW, e.name .. (e.isSet and " *" or ""), { Pct(e.pct) }, { 70 }, KeptColor(e.pct))
    end
    if anySet then
        Text(x, y + 2, COLW, GetString(FURYSTANKTOOLS_JUDGED_AGAINST_THE_MOST_ITS_SET), T.MUTED, TEXT_ALIGN_LEFT, "$(ANTIQUE_FONT)|14|soft-shadow-thin")
        y = y + ROW
    end
    return y
end

local function DrawSkills(s, x, y, w)
    local half = (w - 30) / 2
    for index, label in ipairs({ GetString(FURYSTANKTOOLS_FRONT_BAR), GetString(FURYSTANKTOOLS_BACK_BAR) }) do
        local bar = s.bars[index]
        local bx = x + (index - 1) * (half + 30)
        local by = Head(bx, y, half, label, string.format(GetString(FURYSTANKTOOLS_PCT_OF_THE_TIME_CASTS), Pct0(bar.share * 100)))
        for slot, skill in ipairs(bar.skills) do
            local name = slot == 6 and string.format(GetString(FURYSTANKTOOLS_ULT_SKILL), skill.name) or skill.name
            by = Row(bx, by, half, name, { skill.casts and tostring(skill.casts) or "" }, { 50 }, slot == 6 and T.SUB or T.TEXT)
        end
    end
    return y + 28 + 6 * ROW
end

local function DrawGear(s, x, y, w)
    y = Head(x, y + 10, w, GetString(FURYSTANKTOOLS_GEAR))
    local small = "$(ANTIQUE_FONT)|15|soft-shadow-thin"
    local cols = { { 0, 190 }, { 195, 170 }, { 370, 70 }, { 445, 80 }, { 530, w - 530 } }
    for i, head in ipairs({ GetString(FURYSTANKTOOLS_SLOT), GetString(FURYSTANKTOOLS_SET), GetString(FURYSTANKTOOLS_WEIGHT), GetString(SI_SMITHING_HEADER_TRAIT), GetString(FURYSTANKTOOLS_ENCHANT) }) do
        Text(x + cols[i][1], y, cols[i][2], head, T.SUB, TEXT_ALIGN_LEFT, small)
    end
    y = y + ROW
    for _, row in ipairs(s.gear) do
        -- 2026.12.10.05: a long slot list ("Chest, Hands, Waist, Legs, Feet") takes two lines
        local slots, more = row.slots, nil
        if string.len(slots) > 24 then
            local names = {}
            for name in string.gmatch(slots, "[^,]+") do names[#names + 1] = zo_strtrim(name) end
            if #names > 1 then
                local half = math.ceil(#names / 2)
                slots = table.concat(names, ", ", 1, half) .. ","
                more = table.concat(names, ", ", half + 1)
            end
        end
        for i, text in ipairs({ slots, row.set, row.weight or "", row.trait, row.enchant }) do
            Text(x + cols[i][1], y, cols[i][2], text, T.TEXT, TEXT_ALIGN_LEFT, small)
        end
        y = y + ROW
        if more and more ~= "" then
            Text(x + cols[1][1] + 12, y, cols[1][2] - 12, more, T.TEXT, TEXT_ALIGN_LEFT, small)
            y = y + ROW
        end
    end
    return y
end

local function DrawStars(s, x, y)
    y = Head(x, y, COLW, GetString(FURYSTANKTOOLS_CHAMPION_STARS), GetString(FURYSTANKTOOLS_SLOTTED_2))
    for _, tree in ipairs(s.stars) do
        Text(x, y, COLW, tree.name, T.VIOLET)
        y = y + ROW
        for _, star in ipairs(tree.stars) do
            Text(x + 14, y, COLW - 14, star)
            y = y + ROW
        end
    end
    return y
end

function Q.ShowStats(card, left, top)
    T = TT.Theme
    if not card or not card.stats then return false end
    Build()
    win.card = card
    used = 0
    local s = card.stats
    local who = T.Account(card.account) .. (card.character and card.character ~= "" and ("  ·  " .. card.character) or "")
    Text(40, 70, W - 80, string.format(GetString(FURYSTANKTOOLS_CARD_NO_VETERAN_ASYLUM_SANCTORIUM_HELD),
        who, card.number, (Q.TierName(card.tier)), card.boss or "", Q.ClockText(card.lengthMs)), T.SUB, TEXT_ALIGN_CENTER)
    local top1 = 104
    local yA = DrawHeld(card, s, COL[1], top1)
    local yB = DrawSetup(s, COL[2], DrawDefense(s, COL[2], top1))
    local yC = DrawKept(card, s, COL[3], top1)
    local top2 = math.max(yA, yB, yC) + 16
    local wide = COL[3] - COL[1] - 30
    local yD = DrawGear(s, COL[1], DrawSkills(s, COL[1], top2, wide), wide)
    local yE = DrawStars(s, COL[3], top2)
    for index = used + 1, #pool do pool[index]:SetHidden(true) end
    win:SetHeight(math.max(H, yD + 70, yE + 70))
    win:ClearAnchors()
    if left then
        win:SetAnchor(CENTER, GuiRoot, TOPLEFT, left, top)
    else
        win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end
    if win:IsHidden() then SCENE_MANAGER:ShowTopLevel(win) end
    T.OnTop(win)
    return true
end

function Q.HideStats()
    if win and not win:IsHidden() then SCENE_MANAGER:HideTopLevel(win) end
end

function Q.StatsCenter()
    if not win or win:IsHidden() then return nil end
    return win:GetCenter()
end

------------------------------------------------------------------------------
-- Copy for Discord (2026.12.10.04, Albert): ONE post that sums up the card and page 2, in
-- Discord's own formatting. Discord takes 2,000 characters per message: when a long build goes
-- past LIMIT, the lowest uptimes go first, then the star names. Gear always stays.
-- " · " between items: Discord does not show tabs outside a code block (the one exception to
-- the tabs-in-exports rule).
------------------------------------------------------------------------------
local LIMIT = 1950

-- Discord formatting characters in names (an @account with _ would turn italic).
local function Md(text)
    return (string.gsub(tostring(text or ""), "([%*_~`|>])", "\\%1"))
end

local function TauntText(card)
    local p = card.permille or 0
    return p >= 1000 and "100%" or string.format("%.1f%%", p / 10)
end

local function Post(card, keepEffects, withStars)
    local s = card.stats
    local u = s and s.setup
    local L = {}
    local function add(line) L[#L + 1] = line end
    add(string.format(GetString(FURYSTANKTOOLS_FURY_S_TANK_TOOLSET_QUALIFICATION_CARD), zo_strupper(Q.TierName(card.tier))))
    local who = string.format(GetString(FURYSTANKTOOLS_CARD_NO_2), card.number, Md(card.account))
    if card.character and card.character ~= "" then who = who .. " · " .. Md(card.character) end
    if u then who = string.format(GetString(FURYSTANKTOOLS_WHO_CLASS_RACE_CP), who, u.class, u.race, Num(u.cp)) end
    add("-# " .. who)
    add(string.format(GetString(FURYSTANKTOOLS_VAS_SOLO_HELD_DEATHS_0), Md(card.boss), Q.ClockText(card.lengthMs)))
    local taunt = string.format(GetString(FURYSTANKTOOLS_TAUNT_PCT), TauntText(card))
    if s then
        local skills = ""
        for _, t in ipairs(s.taunt) do skills = skills .. " · " .. Md(t.name) .. " " .. Pct(t.pct) end
        taunt = string.format(GetString(FURYSTANKTOOLS_TAUNT_PCT_SKILLS_CASTS), TauntText(card), skills, s.taunts)
    end
    add(taunt)
    if s then
        add(GetString(FURYSTANKTOOLS_HELD_THE_BOSS_2))
        add(string.format(GetString(FURYSTANKTOOLS_DAMAGE_TAKEN_S_BLOCKED_HEALING_IN),
            Num(s.damage / s.seconds), s.hits > 0 and Pct(s.blocked / s.hits) or "-", Num(s.heal / s.seconds), Num(s.shield / s.seconds)))
        local line = string.format(GetString(FURYSTANKTOOLS_STUNNED_N), s.stuns)
        if s.biggest > 0 then
            line = string.format(GetString(FURYSTANKTOOLS_BIGGEST_HIT_2), Num(s.biggest), Md(s.biggestName),
                s.biggestBlocked and (GetString(FURYSTANKTOOLS_BLOCKED_2)) or GetString(FURYSTANKTOOLS_NOT_BLOCKED), line)
        end
        add(line)
        add(GetString(FURYSTANKTOOLS_DEFENSE_2))
        local function Res(v) return v >= CAP and string.format(GetString(FURYSTANKTOOLS_BOLD_VALUE_CAP), Num(v)) or "**" .. Num(v) .. "**" end
        add(string.format(GetString(FURYSTANKTOOLS_HEALTH_PHYSICAL_SPELL_CRIT_RESIST_BLOCK),
            Num(s.avg.health), Res(s.avg.physical), Res(s.avg.spell), Num(s.avg.critResist), Pct0(s.avg.block)))
    end
    local effects, anySet = {}, false
    for i, e in ipairs(card.effects or {}) do
        if i > keepEffects then break end
        if e.isSet then anySet = true end
        effects[#effects + 1] = Md(e.name) .. (e.isSet and "*" or "") .. " **" .. Pct(e.pct) .. "**"
    end
    if #effects > 0 then
        add(GetString(FURYSTANKTOOLS_KEPT_UP_BY_YOU_2))
        add(table.concat(effects, " · "))
    end
    if s then
        add(GetString(FURYSTANKTOOLS_GEAR_2))
        for _, row in ipairs(s.gear) do
            local parts = { "**" .. Md(row.set) .. "**" }
            if row.weight and row.weight ~= "" then parts[#parts + 1] = row.weight end
            parts[#parts + 1] = row.trait
            parts[#parts + 1] = row.enchant
            add("- " .. Md(string.gsub(row.slots, ": ", " ")) .. ": " .. table.concat(parts, " · "))
        end
        add(GetString(FURYSTANKTOOLS_SKILLS_AND_STARS))
        for index, label in ipairs({ GetString(FURYSTANKTOOLS_FRONT), GetString(FURYSTANKTOOLS_BACK) }) do
            local names, ult = {}, nil
            for slot, skill in ipairs(s.bars[index].skills) do
                if slot == 6 then ult = skill.name else names[#names + 1] = Md(skill.name) end
            end
            add(string.format("**%s** %s · *%s*", label, table.concat(names, ", "), Md(ult)))
        end
        if withStars then
            local trees = {}
            for _, tree in ipairs(s.stars) do
                local stars = {}
                if tree.world then stars = nil end
                for _, star in ipairs(stars and tree.stars or {}) do if star ~= "-" then stars[#stars + 1] = Md(star) end end
                if stars and #stars > 0 then trees[#trees + 1] = table.concat(stars, ", ") end
            end
            if #trees > 0 then add(string.format(GetString(FURYSTANKTOOLS_STARS_LIST), table.concat(trees, " · "))) end
        end
        add(string.format(GetString(FURYSTANKTOOLS_MUNDUS_FOOD_ATTRIBUTES), Md(u.mundus), Md(u.food), u.health, u.magicka, u.stamina))
    end
    add("-# " .. string.format(GetString(anySet and FURYSTANKTOOLS_VS_THE_MOST_ITS_SET_ALLOWS_VERIFY or FURYSTANKTOOLS_VERIFY_FTANK_VERIFY_CODE), card.code, card.account))
    return table.concat(L, "\n")
end

-- The post, cut to fit one Discord message.
function Q.DiscordPost(card)
    local keep, stars = #(card.effects or {}), true
    local text = Post(card, keep, stars)
    while string.len(text) > LIMIT and keep > 0 do
        keep = keep - 1
        text = Post(card, keep, stars)
    end
    if string.len(text) > LIMIT then text = Post(card, keep, false) end
    return text
end

function Q.CopyDiscord(card)
    if not card then return end
    T = TT.Theme
    Q.ShowText(GetString(FURYSTANKTOOLS_COPY_FOR_DISCORD), GetString(FURYSTANKTOOLS_PRESS_CTRL_C_THEN_PASTE_IT),
        Q.DiscordPost(card), true)
end
