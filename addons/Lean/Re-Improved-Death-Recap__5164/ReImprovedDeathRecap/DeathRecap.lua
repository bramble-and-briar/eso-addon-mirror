-- Common Works — Re-Improved Death Recap
--
-- The hits and heals before each death, in a see-through window over the HUD.
-- Built after Solinur's Improved Death Recap. HP comes from each hit's health update,
-- since GetUnitPower inside the combat event still reads the old value.

ReImprovedDeathRecap = ReImprovedDeathRecap or {}
local CW = ReImprovedDeathRecap

local UI = CW.UI
local EM = EVENT_MANAGER
local WM = WINDOW_MANAGER

local NS      = CW.name .. "DeathRecap"
local NS_HIDE = NS .. "Hide"

local MERGE_MS   = 100    -- one source's ability twice inside this is one line
local LEAD_MS    = 2000   -- the combat flag can trail the opening hits
local LATE_MS    = 250    -- the killing blow's event can land after EVENT_PLAYER_DEAD
local KILL_GAP_MS = 1000  -- a last hit further before EVENT_PLAYER_DEAD did not kill
local KILL_INFO_MS = 2000 -- the base recap reads GetKillingAttackInfo this long after EVENT_PLAYER_DEAD
local CHART_MS   = 10000  -- the health chart's span
local LAG_MS     = 150    -- a pet's hit usually lands 0-100ms before its health update, rarely ~900
local EARLY_MS   = 10     -- and an update can land 1ms before its own hit
local HEAL_GAP_MS = 1000  -- a heal's health update can land this far from its event
local HP_LOG_SIZE = 1024  -- health updates kept for the chart; PvP sends tens a second
local HEADER_H   = 30
local PAD        = 8
local BUTTON     = 24
local ARROW_H    = 16     -- ZO_ScrollUpButton's height, which the bar anchors outside itself

local HIT, BLOCK, SHIELD, HEAL, FALL = 1, 2, 3, 4, 5
-- Kind and crit per result; SHIELD lines move no HP.
local RESULTS = {
    [ACTION_RESULT_DAMAGE]            = { HIT },
    [ACTION_RESULT_DOT_TICK]          = { HIT },
    [ACTION_RESULT_CRITICAL_DAMAGE]   = { HIT, true },
    [ACTION_RESULT_DOT_TICK_CRITICAL] = { HIT, true },
    [ACTION_RESULT_BLOCKED]           = { BLOCK },
    [ACTION_RESULT_BLOCKED_DAMAGE]    = { BLOCK },
    [ACTION_RESULT_ABSORBED]          = { SHIELD },
    [ACTION_RESULT_DAMAGE_SHIELDED]   = { SHIELD },
    [ACTION_RESULT_HEAL]              = { HEAL },
    [ACTION_RESULT_HOT_TICK]          = { HEAL },
    [ACTION_RESULT_CRITICAL_HEAL]     = { HEAL, true },
    [ACTION_RESULT_HOT_TICK_CRITICAL] = { HEAL, true },
    [ACTION_RESULT_FALL_DAMAGE]       = { FALL },
}
local AMOUNT_HEX = { [HIT] = "ff8080", [BLOCK] = "ffbf73", [SHIELD] = "a69abf", [HEAL] = "8cf28c", [FALL] = "9999e6" }
local TAG = { [BLOCK] = CW.L.DR_BLOCKED, [SHIELD] = CW.L.DR_ABSORBED }
-- The deep red Shares gives the top attacker.
local CRIT_HEX = "ff0000"

-- Handed out in order of appearance, fresh for each recap.
local TYPE_HEX = {
    [DAMAGE_TYPE_PHYSICAL] = "f4f2e8",
    [DAMAGE_TYPE_FIRE]     = "ff6600",
    [DAMAGE_TYPE_SHOCK]    = "ffff66",
    [DAMAGE_TYPE_OBLIVION] = "d580ff",
    [DAMAGE_TYPE_COLD]     = "b3daff",
    [DAMAGE_TYPE_EARTH]    = "bfa57d",
    [DAMAGE_TYPE_MAGIC]    = "9999ff",
    [DAMAGE_TYPE_DISEASE]  = "c48a9f",
    [DAMAGE_TYPE_POISON]   = "9fb121",
    [DAMAGE_TYPE_BLEED]    = "c20a38",
}

-- Cool hues only, so enemy names never read as damage red or heal green.
local SOURCE_HEX = { "4fc3f7", "9575cd", "90caf9", "ce93d8", "5c8dff", "b39ddb", "80deea", "7e57c2", "64b5f6", "e1bee7" }

-- A ring of the latest events; entries are reused, so the combat path allocates nothing.
local ring, head = {}, 0
-- A ring of every health update. The game never ties HP to a hit, so the recap shows these as is.
local hpT, hpV, hpHead, hpMax = {}, {}, 0, 1
local debuffs, debuffNames = {}, {}   -- effect slot -> ability id / name, each debuff on the player
local combatStart = 0
local seen = {}           -- character name -> @name, from the reticle

local frame, bg, title, divider, list, bar, footDivider, footer, types, combo, older, newer, clip, clipBox, chart
local debuffRow, debuffLabel, debuffIcons = nil, nil, {}
local current = 1         -- the shown death's index in History()
local rows = {}           -- pooled, one per visible line
local lines = {}          -- the shown recap: { time, amount, text, hp, maxHp, plain }
local scroll = 0
local shown, placing, placementRequested, hiddenByCombat = false, false, false, false

local function SV() return CW.SavedVars end

-- This character's deaths, newest first.
local function History()
    local all, id = SV().deathRecapsByChar, GetCurrentCharacterId()
    all[id] = all[id] or {}
    return all[id]
end

local function Key(charName) return zo_strformat("<<1>>", charName) end

-- Recording -----------------------------------------------------------------

local function OnCombat(_, result, _, _, _, _, sourceName, _, _, _, hitValue, _, damageType, _, _, _, abilityId, overflow)
    local info = RESULTS[result]
    -- Nothing taken: an all-overheal heal, or a hit on a corpse (0 with overkill), which
    -- would otherwise become the killing blow.
    if not info or hitValue <= 0 then return end
    local now = GetGameTimeMilliseconds()
    local e = ring[head]
    if e and e.r == result and e.id == abilityId and e.src == sourceName and now - e.t < MERGE_MS then
        e.v, e.over, e.n = e.v + hitValue, e.over + overflow, e.n + 1
    else
        head = head % SV().deathRecapMaxEvents + 1
        e = ring[head] or {}
        ring[head] = e
        e.r, e.id, e.src, e.dt, e.t = result, abilityId, sourceName, damageType, now
        e.v, e.over, e.n = hitValue, overflow, 1
    end
    e.st = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_STAMINA)
end

local function OnHealth(_, _, _, _, value, max)
    hpHead = hpHead % HP_LOG_SIZE + 1
    hpT[hpHead], hpV[hpHead], hpMax = GetGameTimeMilliseconds(), value, max
end

-- Death fades every effect before EVENT_PLAYER_DEAD, so stop at 0 HP and keep what was there.
-- The event's name, since GetAbilityName is often empty for effect ids.
local function OnEffect(_, change, slot, name, _, _, _, _, _, _, effectType, _, _, _, _, abilityId)
    if hpV[hpHead] == 0 then return end
    if change == EFFECT_RESULT_FADED then
        debuffs[slot], debuffNames[slot] = nil, nil
    elseif effectType == BUFF_EFFECT_TYPE_DEBUFF then
        debuffs[slot], debuffNames[slot] = abilityId, name
    end
end

local function OnReticle()
    if IsUnitPlayer("reticleover") then
        seen[Key(GetUnitName("reticleover"))] = GetUnitDisplayName("reticleover")
    end
end

-- Combat events carry only character names; these are the lists that pair one with an @name.
local function PlayerNames()
    local names = ZO_ShallowTableCopy(seen)
    local function add(char, at) names[Key(char)] = at end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        add(GetUnitName(tag), GetUnitDisplayName(tag))
    end
    for i = 1, GetNumFriends() do
        local hasChar, char = GetFriendCharacterInfo(i)
        if hasChar then add(char, (GetFriendInfo(i))) end
    end
    for g = 1, GetNumGuilds() do
        local id = GetGuildId(g)
        for i = 1, GetNumGuildMembers(id) do
            local hasChar, char = GetGuildMemberCharacterInfo(id, i)
            if hasChar then add(char, (GetGuildMemberInfo(id, i))) end
        end
    end
    if IsActiveWorldBattleground() then
        for i = 1, GetNumScoreboardEntries() do add(GetScoreboardEntryInfo(i)) end
    end
    return names
end

-- Display --------------------------------------------------------------------

local function Num(n) return ZO_CommaDelimitNumber(n) end

-- Fixed columns, so time, health, amount and text line up row to row.
local function RowHeight() return SV().deathRecapFontSize + 8 end
local function TimeWidth() return SV().deathRecapFontSize * 3.5 end
local function BarWidth() return SV().deathRecapFontSize * 5 end
local function AmountWidth() return SV().deathRecapFontSize * 4 end

local function Text(e, sourceHex)
    local kind, crit = RESULTS[e.r][1], RESULTS[e.r][2]
    local amount = "|c" .. (crit and kind ~= HEAL and CRIT_HEX or AMOUNT_HEX[kind]) .. (kind == HEAL and "+" or "") .. Num(e.v) .. "|r"
    local text = e.n > 1 and "×" .. e.n .. "  " or ""
    if kind == FALL then
        text = text .. CW.L.DR_FALL
    else
        -- name and icon come only on a killing blow taken from the base recap.
        local who = e.at or zo_strformat("<<C:1>>", e.src)
        text = text .. zo_iconFormat(e.icon or GetAbilityIcon(e.id), "100%", "100%")
            .. " |c" .. (kind == HEAL and AMOUNT_HEX[HEAL] or "ffffff") .. zo_strformat("<<C:1>>", e.name or GetAbilityName(e.id))
            .. "|r" .. (who ~= "" and " - |c" .. sourceHex .. who .. "|r" or "")
    end
    if TAG[kind] then text = text .. " |c" .. (kind == BLOCK and AMOUNT_HEX[BLOCK] or "cccccc") .. TAG[kind] .. "|r" end
    if crit then text = text .. " |c" .. (kind == HEAL and AMOUNT_HEX[HEAL] or CRIT_HEX) .. CW.L.DR_CRIT .. "|r" end
    if e.over > 0 and kind ~= HEAL then text = text .. string.format(CW.L.DR_OVERKILL, Num(e.over)) end
    local threshold = SV().deathRecapStamina
    if threshold == 0 or e.st < threshold then
        text = text .. string.format("  |c33cc66" .. CW.L.DR_STAMINA .. "|r", Num(e.st))
    end
    return amount, text
end

-- Tick i is (i - 1)s back from the death; 0s, 5s and 10s get half again the size.
local function TickPt(i)
    local pt = zo_max(8, SV().deathRecapFontSize - 5)
    return (i - 1) % 5 == 0 and zo_round(pt * 1.5) or pt
end

local function Font(pt)
    UI.RefreshFontChoices()
    local a = SV().appearance
    local face = UI.FONTS[a.typeface] or UI.FONTS[CW.defaults.appearance.typeface]
    return string.format("%s|%d|soft-shadow-thick", face, pt)
end

local function StyleRow(row, i)
    local pt = SV().deathRecapFontSize
    local rh, font = RowHeight(), Font(pt)
    row:ClearAnchors()
    row:SetAnchor(TOPLEFT, list, TOPLEFT, 0, (i - 1) * rh)
    row:SetAnchor(TOPRIGHT, list, TOPRIGHT, 0, (i - 1) * rh)
    row:SetHeight(rh)
    row.time:SetDimensions(TimeWidth(), rh)
    row.back:SetDimensions(BarWidth(), rh - 4)
    row.amount:SetDimensions(AmountWidth(), rh)
    row.time:SetFont(Font(zo_max(8, pt - 3)))
    row.hp:SetFont(font)
    row.amount:SetFont(font)
    row.text:SetFont(font)
end

local function TakeRow(i)
    if rows[i] then return rows[i] end
    local row = WM:CreateControl(nil, list, CT_CONTROL)
    local function Label(parent, align)
        local label = WM:CreateControl(nil, parent, CT_LABEL)
        label:SetHorizontalAlignment(align)
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        label:SetDrawLayer(DL_CONTROLS)
        label:SetDrawLevel(3)
        return label
    end
    -- Right-aligned, so the decimal points and digits stack.
    row.time = Label(row, TEXT_ALIGN_RIGHT)
    row.time:SetAnchor(LEFT, row, LEFT, 0, 0)
    row.time:SetColor(0.67, 0.67, 0.67, 1)
    row.back = UI.CreateSolidBar(nil, row, 1)
    row.back:SetDrawLayer(DL_CONTROLS)
    row.back:SetCenterColor(0, 0, 0, 0.45)
    row.back:SetAnchor(LEFT, row.time, RIGHT, 8, 0)
    row.fill = UI.CreateSolidBar(nil, row.back, 2)
    row.fill:SetDrawLayer(DL_CONTROLS)
    row.fill:SetAnchor(TOPLEFT, row.back, TOPLEFT, 0, 0)
    row.fill:SetAnchor(BOTTOMLEFT, row.back, BOTTOMLEFT, 0, 0)
    row.hp = Label(row.back, TEXT_ALIGN_CENTER)
    row.hp:SetAnchorFill(row.back)
    row.amount = Label(row, TEXT_ALIGN_RIGHT)
    row.amount:SetAnchor(LEFT, row.back, RIGHT, 0, 0)
    row.text = Label(row, TEXT_ALIGN_LEFT)
    row.text:SetAnchor(LEFT, row.amount, RIGHT, 10, 0)
    row.text:SetAnchor(RIGHT, row, RIGHT, 0, 0)
    row.text:SetMaxLineCount(1)
    row.text:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    rows[i] = row
    StyleRow(row, i)
    return row
end

-- Red at empty, yellow at half, green at full.
local function HpColor(f)
    return zo_min(1, 2 - 2 * f), zo_min(1, 2 * f), 0.25
end

local function Draw()
    local visible = zo_max(1, zo_floor(list:GetHeight() / RowHeight()))
    local overflow = zo_max(0, #lines - visible)
    scroll = zo_clamp(scroll, 0, overflow)
    -- The bar's handler ignores a value it already has, so this cannot loop.
    bar:SetHidden(overflow == 0)
    bar:SetMinMax(0, overflow)
    bar:SetValue(scroll)
    for i = 1, zo_max(visible, #rows) do
        local line = i <= visible and lines[scroll + i]
        local row = line and TakeRow(i) or rows[i]
        if row then
            row:SetHidden(not line)
            if line then
                local f = line.hp and zo_clamp(line.hp / line.maxHp, 0, 1) or 0
                row.fill:SetHidden(f == 0)
                row.fill:SetWidth(BarWidth() * f)
                local r, g, b = HpColor(f)
                row.fill:SetCenterColor(r, g, b, 0.85)
                row.time:SetText(line.time)
                row.hp:SetText(line.hp and Num(line.hp) .. (line.est and "?" or "") or "")
                local grey = line.est and 0.7 or 1
                row.hp:SetColor(grey, grey, grey, 1)
                row.amount:SetText(line.amount)
                row.text:SetText(line.text)
            end
        end
    end
end

-- Health chart: the last 10s before the death, so a burst reads as a cliff at the right edge.
local TICK_MS = 1000
local parsed = setmetatable({}, { __mode = "k" })
local segs, ticks, nSeg, nTick = {}, {}, 0, 0
local band, killLabel, skull

local function Seg(x0, y0, x1, y1, thickness, r, g, b, a)
    nSeg = nSeg + 1
    local s = segs[nSeg]
    if not s then
        s = WM:CreateControl(nil, chart, CT_LINE)
        segs[nSeg] = s
    end
    s:SetHidden(false)
    -- Pooled: a hold may reuse a step's gradient, which would tint its color.
    s:ClearGradientColors()
    s:SetThickness(thickness)
    s:SetColor(r, g, b, a)
    ZO_Anchor_LineInContainer(s, chart, x0, y0, x1, y1)
    return s
end

local function Tick(text, x, y, point)
    nTick = nTick + 1
    local l = ticks[nTick]
    if not l then
        l = WM:CreateControl(nil, chart, CT_LABEL)
        l:SetFont(Font(TickPt(nTick)))
        l:SetColor(1, 1, 1, 1)
        ticks[nTick] = l
    end
    l:SetHidden(false)
    l:SetText(text)
    l:ClearAnchors()
    l:SetAnchor(point, chart, TOPLEFT, x, y)
end


-- The saved health updates as { t, hp, f }, f the HP fraction. Empty for deaths saved before the log.
-- Saved as chunks since 12/5; a plain string before.
local function HpLog(death)
    local pts = parsed[death]
    if not pts then
        pts = {}
        local log = type(death.hp) == "table" and table.concat(death.hp) or death.hp or ""
        for t, hp in log:gmatch("(-?%d+):(%d+)") do
            hp = tonumber(hp)
            pts[#pts + 1] = { t = tonumber(t), hp = hp, f = zo_clamp(hp / death.maxHp, 0, 1) }
        end
        parsed[death] = pts
    end
    return pts
end

-- The killing hit's 0 HP update can go missing; the chart still ends at 0 HP at 0s.
local DEATH = { t = 0, f = 0 }

-- HP as steps: hits land instantly, so hold flat, then drop or climb straight. Holds take
-- their HP's color; each step fades from its higher HP to its lower.
local function DrawChart(width)
    for _, s in ipairs(segs) do s:SetHidden(true) end
    for _, l in ipairs(ticks) do l:SetHidden(true) end
    band:SetHidden(true)
    killLabel:SetHidden(true)
    skull:SetHidden(true)
    nSeg, nTick = 0, 0
    local death = History()[current]
    local w, h = width or chart:GetWidth(), SV().deathRecapChartHeight
    if chart:IsHidden() or w <= 0 or not death then return end
    local pts = HpLog(death)
    if #pts < 2 then return end
    -- Updates after the killing hit fold onto the right edge.
    local t0 = -CHART_MS
    local function X(t) return zo_clamp((t - t0) / CHART_MS * w, 0, w) end

    -- Seconds counted back from the killing hit at 0, with a faint line up each. 0s centers on
    -- its tick, hanging into the gap under the scroll bar.
    Seg(0, h, w, h, 1, 1, 1, 1, 1)
    for t = 0, t0, -TICK_MS do
        local x = X(t)
        Seg(x, h, x, h + 4, 1, 1, 1, 1, 1)
        Seg(x, 0, x, h, 1, 1, 1, 1, 0.12)
        Tick(string.format("%ds", t / 1000), x, h + 3, x < 10 and TOPLEFT or TOP)
    end
    skull:SetHidden(false)
    skull:ClearAnchors()
    skull:SetAnchor(TOP, ticks[1], BOTTOM)

    -- The kill runs from when HP left 90% (the update after the last one at 90%+) to the killing hit.
    local start = pts[1].t
    for i = #pts, 1, -1 do
        if pts[i].f >= 0.9 then start = (pts[i + 1] or pts[i]).t break end
    end
    band:SetHidden(false)
    band:ClearAnchors()
    band:SetAnchor(TOPLEFT, chart, TOPLEFT, X(start), 0)
    band:SetAnchor(BOTTOMRIGHT, chart, TOPLEFT, w, h)
    killLabel:SetHidden(false)
    killLabel:SetText(string.format("%.1fs to", -start / 1000))

    for i = 2, #pts + 1 do
        local p0, p1 = pts[i - 1], pts[i] or pts[#pts].f > 0 and DEATH
        if p1 and p1.t >= t0 then
            local x0, x1 = X(p0.t), X(p1.t)
            local f0, f1 = p0.f, p1.f
            local r, g, b = HpColor(f0)
            Seg(x0, h - f0 * h, x1, h - f0 * h, 2, r, g, b, 1)
            if f0 ~= f1 then
                local hi, lo = zo_max(f0, f1), zo_min(f0, f1)
                local r1, g1, b1 = HpColor(hi)
                local r2, g2, b2 = HpColor(lo)
                Seg(x1, h - hi * h, x1, h - lo * h, 2, 1, 1, 1, 1)
                    :SetGradientColors(ORIENTATION_VERTICAL, r1, g1, b1, 1, r2, g2, b2, 1)
            end
        end
    end
end

-- "name (n%)" per entry, biggest first, the share in red that deepens with size.
local function Shares(entries, total)
    table.sort(entries, function(a, b) return a.dmg > b.dmg end)
    local top, out = entries[1] and entries[1].dmg or 0, {}
    for i, a in ipairs(entries) do
        local pale = zo_round(200 * (1 - (top > 0 and a.dmg / top or 0)))
        out[i] = string.format("%s (|cff%02x%02x%d%%|r)", a.name, pale, pale,
            total > 0 and zo_round(100 * a.dmg / total) or 0)
    end
    return table.concat(out, ", ")
end

local function ShowDebuffs(ids, names)
    local size = zo_round((RowHeight() - 4) * 1.3)
    debuffRow:SetHeight(#ids > 0 and size + 4 or 0)
    debuffLabel:SetHidden(#ids == 0)
    for i = 1, zo_max(#ids, #debuffIcons) do
        local icon = debuffIcons[i]
        if not icon then
            icon = WM:CreateControl(nil, debuffRow, CT_TEXTURE)
            -- On the default layer the window took the mouse instead.
            icon:SetDrawLayer(DL_CONTROLS)
            icon:SetMouseEnabled(true)
            icon:SetHandler("OnMouseEnter", function(self)
                InitializeTooltip(InformationTooltip, self, BOTTOM, 0, -4)
                SetTooltipText(InformationTooltip, zo_strformat("<<C:1>>", self.name))
            end)
            icon:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
            debuffIcons[i] = icon
        end
        -- Deaths saved before names were kept fall back to the ability name.
        icon.name = names and names[i] or ids[i] and GetAbilityName(ids[i])
        icon:SetHidden(not ids[i])
        if ids[i] then
            icon:SetTexture(GetAbilityIcon(ids[i]))
            icon:SetDimensions(size, size)
            icon:ClearAnchors()
            icon:SetAnchor(LEFT, debuffLabel, RIGHT, 4 + (i - 1) * (size + 4), 0)
        end
    end
end

local function ShowDeath(index)
    local death = History()[index]
    current = index
    older:SetEnabled(index < #History())
    newer:SetEnabled(index > 1)
    ZO_ClearTable(lines)
    scroll = math.huge   -- the death itself is the last line
    if not death then
        footer:SetText(CW.L.DR_NONE)
        types:SetText("")
        ShowDebuffs({})
        Draw()
        DrawChart()
        return
    end
    -- Never counted as your own attacker.
    local me = Key(GetUnitName("player"))
    -- You and anyone who healed you are white; the cool palette is for enemies.
    local colors, count = { [me] = "ffffff" }, 0
    local heals = {}
    for _, e in ipairs(death.events) do
        if RESULTS[e.r][1] == HEAL then colors[Key(e.src)], heals[#heals + 1] = "ffffff", e.t end
    end
    -- HP rises no heal line explains are regeneration: a flat tick every 2s, with no event.
    local pts, regen = HpLog(death), {}
    for k = 2, #pts do
        local p, gain = pts[k], pts[k].hp - pts[k - 1].hp
        if gain > 0 then
            local healed = false
            for _, t in ipairs(heals) do
                if zo_abs(t - p.t) <= HEAL_GAP_MS then healed = true break end
            end
            if not healed then regen[#regen + 1] = { t = p.t, gain = gain, hp = p.hp } end
        end
    end
    local items, r = {}, 1
    for _, e in ipairs(death.events) do
        while regen[r] and regen[r].t < e.t do items[#items + 1], r = regen[r], r + 1 end
        -- Deaths saved before 12/5 evening kept corpse hits.
        if e.v > 0 then items[#items + 1] = e end
    end
    for k = r, #regen do items[#items + 1] = regen[k] end
    -- The killing blow is the last line that took HP, overkill or not.
    local kill = 0
    for i, e in ipairs(items) do
        local kind = not e.gain and RESULTS[e.r][1]
        if kind and kind ~= HEAL and kind ~= SHIELD then kill = i end
    end
    local recovery = "|c" .. AMOUNT_HEX[HEAL] .. GetString("SI_DERIVEDSTATS", STAT_HEALTH_REGEN_COMBAT) .. "|r"
    local j, used, known = 0, 0, nil   -- used: the last update a line took; known: the last line with HP
    -- Lists for Shares, with lookups kept apart: damage type ids are small integers.
    local attackers, attackerOf, byType, typeOf, total = {}, {}, {}, {}, 0
    for i, e in ipairs(items) do
        if e.gain then
            lines[#lines + 1] = { time = string.format("%.2fs", e.t / 1000), hp = e.hp, maxHp = death.maxHp,
                amount = "|c" .. AMOUNT_HEX[HEAL] .. "+" .. Num(e.gain) .. "|r", text = recovery }
            known = lines[#lines]
        else
            -- Keyed without the ^Mx gender suffix, which only some name sources carry.
            local src = Key(e.src)
            if not colors[src] then
                count = count + 1
                colors[src] = SOURCE_HEX[(count - 1) % #SOURCE_HEX + 1]
            end
            local kind = RESULTS[e.r][1]
            if kind ~= HEAL and src ~= "" and src ~= me then
                local a = attackerOf[src]
                if not a then
                    a = { name = "|c" .. colors[src] .. (e.at or zo_strformat("<<C:1>>", e.src)) .. "|r", dmg = 0 }
                    attackerOf[src] = a
                    attackers[#attackers + 1] = a
                end
                -- Share of HP lost: what a shield absorbed never reached you.
                if kind ~= SHIELD then
                    a.dmg = a.dmg + e.v
                    total = total + e.v
                end
            end
            -- Recaps saved before damage types were recorded have no e.dt.
            if kind ~= HEAL and kind ~= SHIELD and e.dt then
                local t = typeOf[e.dt]
                if not t then
                    t = { name = "|c" .. (TYPE_HEX[e.dt] or "e6e6e6") .. GetString("SI_DAMAGETYPE", e.dt) .. "|r", dmg = 0 }
                    typeOf[e.dt] = t
                    byType[#byType + 1] = t
                end
                t.dmg = t.dmg + e.v
            end
            -- HP after the hit: its update can trail it, but never take the next line's. Lines
            -- sharing a millisecond share one window.
            local g = i
            while items[g + 1] and items[g + 1].t == e.t do g = g + 1 end
            local bound = zo_max(e.t, zo_min(e.t + LAG_MS, (items[g + 1] and items[g + 1].t or math.huge) - EARLY_MS))
            while pts[j + 1] and pts[j + 1].t <= bound do j = j + 1 end
            -- Only an update in that window no line took yet is this line's; without one the bar
            -- stays empty, since the game never ties HP to a hit. Prefer the one that moved HP by
            -- exactly this hit. The kill shows the HP it took: hitValue is capped at the HP left.
            local want, took = kind == HEAL and e.v or -e.v
            -- A shield moves no HP, so any update near it is another line's.
            for k = kind ~= SHIELD and j or 0, used + 1, -1 do
                if pts[k].t < e.t - EARLY_MS then break end
                -- Only an update that moved HP this line's way: some repeat the last value.
                local moved = k > 1 and pts[k].hp - pts[k - 1].hp or 0
                if moved * want > 0 then took = took or k end
                if moved == want then took = k break end
            end
            local hp = took and pts[took].hp
            -- A same-millisecond sibling may still take a later update in the shared window.
            if took then used = g > i and took or j end
            if i == kill then hp = e.v end
            -- No update of its own: estimated from the last line with HP and this line's amount.
            local est
            if not hp and kind ~= SHIELD then
                local base = known and known.hp or pts[j] and pts[j].hp
                if base then hp, est = zo_clamp(base + want, 0, death.maxHp), true end
            end
            local amount, text = Text(e, colors[src])
            lines[#lines + 1] = { time = string.format("%.2fs", e.t / 1000), amount = amount, text = text,
                hp = hp, est = est, maxHp = death.maxHp }
            if hp then known = lines[#lines] end
        end
    end
    for _, l in ipairs(lines) do
        -- Without color and icon markup: the copy box is for pasting elsewhere.
        l.plain = (string.format("%s  %s  %s  %s", l.time, l.hp and Num(l.hp) .. (l.est and "?" or "") or "", l.amount, l.text)
            :gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|t.-|t", ""))
    end
    footer:SetText(#attackers == 0 and string.format(CW.L.DR_ATTACKERS, 0)
        or string.format(CW.L.DR_ATTACKERS_NAMED, #attackers, Shares(attackers, total)))
    local typeTotal = 0
    for _, t in ipairs(byType) do typeTotal = typeTotal + t.dmg end
    types:SetText(#byType == 0 and "" or string.format(CW.L.DR_DAMAGE_TYPES, Shares(byType, typeTotal)))
    -- Deaths saved before debuffs were recorded have none.
    ShowDebuffs(death.debuffs or {}, death.debuffNames)
    Draw()
    DrawChart()
end

local function RefreshDeaths()
    combo:ClearItems()
    for i, death in ipairs(History()) do
        combo:AddItem(combo:CreateItemEntry(death.label, function(_, _, _, changed)
            if changed then ShowDeath(i) end
        end), ZO_COMBOBOX_SUPPRESS_UPDATE)
    end
    combo:UpdateItems()
    if #History() > 0 then combo:SelectItemByIndex(1, true) else combo:SetSelectedItemText("") end
    ShowDeath(1)
end

local function ApplyVisibility()
    if not frame then return end
    local was = placing
    placing = placementRequested and SV().deathRecapEnabled and UI.SettingsPanelOpen()
    -- Preview right of the settings panel, which would hide a recap placed on the left.
    if placing and not was then
        frame:ClearAnchors()
        frame:SetAnchor(TOPLEFT, CW.settingsPanel, TOPRIGHT, 40, 0)
    elseif was and not placing then
        UI.ApplyWidgetPosition(frame, "deathRecapPosition")
    end
    frame:SetMovable(not (placing or SV().deathRecapLocked))
    frame:SetHidden(not (placing or (shown and CW.inGameplay)))
end

local function SetShown(on)
    EM:UnregisterForUpdate(NS_HIDE)
    shown = on
    ApplyVisibility()
end

local function Copy()
    local plain = {}
    for i, line in ipairs(lines) do plain[i] = line.plain end
    clipBox:SetText(table.concat(plain, "\n"))
    clip:SetHidden(false)
    clipBox:TakeFocus()
    clipBox:SelectAll()
end

-- One texture serves all three states when only up is given.
local function Button(name, tooltip, onClick, up, down, over)
    local b = WM:CreateControl("RIDR_DeathRecap" .. name, frame, CT_BUTTON)
    b:SetDimensions(BUTTON, BUTTON)
    b:SetNormalTexture(up)
    b:SetPressedTexture(down or up)
    b:SetMouseOverTexture(over or up)
    b:SetHandler("OnClicked", onClick)
    b:SetHandler("OnMouseEnter", function(self)
        InitializeTooltip(InformationTooltip, self, BOTTOM, 0, -4)
        SetTooltipText(InformationTooltip, tooltip)
    end)
    b:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
    return b
end

local function Divider(name)
    local d = UI.CreateSolidBar(name, frame, 1)
    d:SetDrawLayer(DL_CONTROLS)
    return d
end

local function BuildFrame()
    if frame then return end
    frame = WM:CreateTopLevelWindow("RIDR_DeathRecap")
    frame:SetClampedToScreen(true)
    frame:SetMouseEnabled(true)
    frame:SetDimensionConstraints(360, 120, 1600, 1000)
    frame:SetHidden(true)
    frame:SetHandler("OnMoveStop", function(self) UI.SaveWidgetPosition(self, "deathRecapPosition") end)
    frame:SetHandler("OnResizeStop", function(self)
        -- The preview anchor is on the settings panel, not a position to keep.
        if not placing then UI.SaveWidgetPosition(self, "deathRecapPosition") end
        SV().deathRecapSize = { zo_round(self:GetWidth()), zo_round(self:GetHeight()) }
    end)

    bg = UI.CreateSolidBar("RIDR_DeathRecapBg", frame, 0)
    bg:SetDrawLayer(DL_BACKGROUND)
    bg:SetAnchorFill(frame)

    -- Marks the edges to grab for resizing, even with no background.
    local border = UI.CreateSolidBar("RIDR_DeathRecapBorder", frame, 2)
    border:SetAnchorFill(frame)
    border:SetCenterColor(0, 0, 0, 0)
    border:SetEdgeTexture("", 1, 1, 3, 0)
    border:SetEdgeColor(0, 0, 0, 1)

    local close = Button("Close", GetString(SI_DIALOG_CLOSE), function() SetShown(false) end,
        "EsoUI/Art/Buttons/decline_up.dds", "EsoUI/Art/Buttons/decline_down.dds", "EsoUI/Art/Buttons/decline_over.dds")
    close:SetAnchor(TOPRIGHT, frame, TOPRIGHT, -PAD, PAD - 2)
    local copy = Button("Copy", CW.L.DR_COPY, Copy,
        "EsoUI/Art/Buttons/edit_up.dds", "EsoUI/Art/Buttons/edit_down.dds", "EsoUI/Art/Buttons/edit_over.dds")
    copy:SetAnchor(RIGHT, close, LEFT, -4, 0)

    -- The tracker chrome's cog, opening straight to this feature's settings page.
    local gear = Button("Settings", CW.L.OPEN_SETTINGS, function() CW.ShowSettingsAt("pvp", "deathRecap") end,
        "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_settings.dds")
    gear:SetAnchor(RIGHT, copy, LEFT, -6, 0)

    local box = WM:CreateControlFromVirtual("RIDR_DeathRecapDeaths", frame, "ZO_ComboBox")
    box:SetDimensions(168, BUTTON)
    box:SetAnchor(RIGHT, gear, LEFT, -6, 0)
    combo = ZO_ComboBox_ObjectFromContainer(box)
    combo:SetSortsItems(false)

    -- History is newest first, so older is the next index. Older mirrors the right
    -- arrow: the stock left arrow is drawn in a different style.
    local function Arrow(name, tooltip, step)
        local art = "EsoUI/Art/Buttons/rightArrow_"
        local b = Button(name, tooltip, function()
            combo:SelectItemByIndex(current + step, true)
            ShowDeath(current + step)
        end, art .. "up.dds", art .. "down.dds", art .. "over.dds")
        b:SetDisabledTexture(art .. "disabled.dds")
        return b
    end
    newer = Arrow("Newer", CW.L.DR_NEWER, -1)
    newer:SetAnchor(RIGHT, box, LEFT, -6, 0)
    older = Arrow("Older", CW.L.DR_OLDER, 1)
    older:SetTextureCoords(1, 0, 0, 1)
    older:SetAnchor(RIGHT, newer, LEFT, -2, 0)

    title = WM:CreateControl("RIDR_DeathRecapTitle", frame, CT_LABEL)
    title:SetText(CW.L.DR_TITLE)
    title:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    title:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    title:SetAnchor(TOPLEFT, frame, TOPLEFT, PAD, PAD)
    title:SetAnchor(BOTTOMRIGHT, older, BOTTOMLEFT, -PAD, 0)

    divider = Divider("RIDR_DeathRecapDivider")
    footDivider = Divider("RIDR_DeathRecapFootDivider")

    local function FooterLine(name)
        local label = WM:CreateControl(name, frame, CT_LABEL)
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        label:SetMaxLineCount(1)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        return label
    end
    types = FooterLine("RIDR_DeathRecapTypes")
    debuffRow = WM:CreateControl("RIDR_DeathRecapDebuffs", frame, CT_CONTROL)
    debuffRow:SetAnchor(BOTTOMLEFT, frame, BOTTOMLEFT, PAD, -PAD)
    debuffRow:SetAnchor(BOTTOMRIGHT, frame, BOTTOMRIGHT, -PAD, -PAD)
    types:SetAnchor(BOTTOMLEFT, debuffRow, TOPLEFT, 0, 0)
    types:SetAnchor(BOTTOMRIGHT, debuffRow, TOPRIGHT, 0, 0)
    debuffLabel = FooterLine("RIDR_DeathRecapDebuffLabel")
    debuffLabel:SetParent(debuffRow)
    debuffLabel:SetAnchor(LEFT, debuffRow, LEFT, 0, 0)
    debuffLabel:SetText(CW.L.DR_DEBUFFS)
    footer = FooterLine("RIDR_DeathRecapFooter")
    footer:SetAnchor(BOTTOMLEFT, types, TOPLEFT, 0, 0)
    footer:SetAnchor(BOTTOMRIGHT, types, TOPRIGHT, 0, 0)

    list = WM:CreateControl("RIDR_DeathRecapList", frame, CT_CONTROL)
    list:SetMouseEnabled(true)
    -- Rows reflow live while resizing, and once the first layout gives the list a height.
    list:SetHandler("OnRectChanged", Draw)
    -- Shift pages, as IDR's wheel did.
    list:SetHandler("OnMouseWheel", function(self, delta, _, _, shift)
        scroll = scroll - (shift and delta * zo_floor(self:GetHeight() / RowHeight()) or delta)
        Draw()
    end)

    chart = WM:CreateControl("RIDR_DeathRecapChart", frame, CT_CONTROL)
    -- Inside OnRectChanged GetWidth can still read the old rect, so take the event's.
    -- Built hidden, the first draw has no width; showing the window redraws it.
    chart:SetHandler("OnRectChanged", function(_, left, _, right) DrawChart(right - left) end)
    chart:SetHandler("OnEffectivelyShown", function() DrawChart() end)
    band = UI.CreateSolidBar("RIDR_DeathRecapKillBand", chart, 0)
    band:SetCenterColor(1, 1, 1, 0.1)
    skull = WM:CreateControl("RIDR_DeathRecapSkull", chart, CT_TEXTURE)
    skull:SetTexture("EsoUI/Art/TargetMarkers/Gamepad/Target_White_Skull.dds")
    skull:SetColor(1, 0.2, 0.2, 1)
    -- Reads "x.xs to" into the skull under 0s.
    killLabel = WM:CreateControl("RIDR_DeathRecapKill", chart, CT_LABEL)
    killLabel:SetAnchor(RIGHT, skull, LEFT, -4, 0)
    killLabel:SetColor(1, 1, 1, 1)

    -- Inset by one arrow height to keep the externally anchored buttons beside the list.
    bar = WM:CreateControlFromVirtual("RIDR_DeathRecapBar", frame, "ZO_VerticalScrollbarBase")
    bar:SetAnchor(TOPLEFT, list, TOPRIGHT, 4, ARROW_H)
    bar:SetAnchor(BOTTOMLEFT, list, BOTTOMRIGHT, 4, -ARROW_H)
    bar:SetValueStep(1)
    -- The base bar idles at 50% alpha until hovered. Its fade reads over, so pin that and drop
    -- the exit handlers that clear it.
    bar.over, bar.targetAlpha = true, 1
    bar:SetAlpha(1)
    bar:SetHandler("OnMouseExit", nil)
    bar:SetHandler("OnValueChanged", function(_, value)
        value = zo_round(value)
        if value == scroll then return end
        scroll = value
        Draw()
    end)
    for name, dir in pairs({ Up = -1, Down = 1 }) do
        local arrow = bar:GetNamedChild(name)
        arrow:SetHandler("OnClicked", function()
            scroll = scroll + dir
            Draw()
        end)
        arrow:SetHandler("OnMouseExit", nil)
    end

    clip = WM:CreateControlFromVirtual("RIDR_DeathRecapClip", frame, "ZO_EditBackdrop")
    clip:SetAnchorFill(list)
    clip:SetDrawTier(DT_HIGH)
    clip:SetHidden(true)
    clipBox = WM:CreateControlFromVirtual("RIDR_DeathRecapClipBox", clip, "ZO_DefaultEditMultiLineForBackdrop")
    clipBox:SetMaxInputChars(20000)
    clipBox:SetHandler("OnFocusLost", function() clip:SetHidden(true) end)

    UI.ApplyWidgetPosition(frame, "deathRecapPosition")
    UI.ApplyDeathRecapStyle()
    RefreshDeaths()
end

-- Repaints from settings and the quest tracker's typeface; UI.SyncTheme calls it too.
function UI.ApplyDeathRecapStyle()
    if not frame then return end
    local sv, a = SV(), SV().appearance
    local font, rh = Font(sv.deathRecapFontSize), RowHeight()
    frame:SetDimensions(sv.deathRecapSize[1], sv.deathRecapSize[2])
    frame:SetMovable(not (placing or sv.deathRecapLocked))
    frame:SetResizeHandleSize(sv.deathRecapLocked and 0 or 8)
    bg:SetCenterColor(0, 0, 0, sv.deathRecapOpacity / 100)
    title:SetFont(Font(a.pt.title))
    title:SetColor(unpack(a.headerColor))
    for _, label in ipairs({ footer, types, debuffLabel }) do
        label:SetFont(font)
        label:SetColor(unpack(a.headerColor))
        label:SetHeight(rh)
    end
    for _, d in ipairs({ divider, footDivider }) do
        d:SetHeight(a.dividerHeight)
        d:SetCenterColor(unpack(a.dividerColor))
    end
    divider:ClearAnchors()
    divider:SetAnchor(TOPLEFT, frame, TOPLEFT, PAD, HEADER_H + PAD)
    divider:SetAnchor(TOPRIGHT, frame, TOPRIGHT, -PAD, HEADER_H + PAD)
    footDivider:ClearAnchors()
    footDivider:SetAnchor(BOTTOMLEFT, footer, TOPLEFT, 0, -4)
    footDivider:SetAnchor(BOTTOMRIGHT, footer, TOPRIGHT, 0, -4)
    -- At height 0 the chart collapses and the list runs down to the footer.
    local ch = sv.deathRecapChartHeight
    chart:SetHidden(ch == 0)
    -- The axis labels and the skull under 0s hang below the plot, inside the chart's height.
    local big = TickPt(1)
    skull:SetDimensions(big, big)
    chart:SetHeight(ch > 0 and ch + 3 + zo_ceil(big * 2.4) or 0)
    chart:ClearAnchors()
    chart:SetAnchor(BOTTOMLEFT, footDivider, TOPLEFT, 0, ch > 0 and -8 or 0)
    chart:SetAnchor(BOTTOMRIGHT, footDivider, TOPRIGHT, -ZO_SCROLL_BAR_WIDTH - 4, ch > 0 and -8 or 0)
    list:ClearAnchors()
    list:SetAnchor(TOPLEFT, divider, BOTTOMLEFT, 0, 4)
    list:SetAnchor(BOTTOMRIGHT, chart, TOPRIGHT, 0, -4)
    for i, row in ipairs(rows) do StyleRow(row, i) end
    for i, l in ipairs(ticks) do l:SetFont(Font(TickPt(i))) end
    killLabel:SetFont(Font(zo_round((sv.deathRecapFontSize + 4) * 0.7)))
    clipBox:SetFont(font)
end

-- Events ---------------------------------------------------------------------

local function Snapshot(deathT)
    local sv = SV()
    local from = combatStart - LEAD_MS
    -- Oldest first from head is time order. Entries are taken as is: the ring is cleared below.
    local events, max = {}, sv.deathRecapMaxEvents
    for i = 1, max do
        local e = ring[(head + i - 1) % max + 1]
        if e and e.t >= from and e.t <= deathT + LATE_MS then events[#events + 1] = e end
    end
    -- 0s is the killing hit (EVENT_PLAYER_DEAD trails it by up to 0.6s): the latest damage, as
    -- HP 0 and overkill can't mark it (shared HP reads, cheat-death, a missed 0 HP update).
    local k
    for i = #events, 1, -1 do
        local kind = RESULTS[events[i].r][1]
        if kind ~= HEAL and kind ~= SHIELD then k = events[i].t break end
    end
    if k and k >= deathT - KILL_GAP_MS then
        deathT = k
    else
        -- Not logged, as with falling off the map: add the base recap's killing blow as is.
        for i = 1, GetNumKillingAttacks() do
            local name, damage, icon, killing = GetKillingAttackInfo(i)
            if killing then
                events[#events + 1] = { t = deathT, r = ACTION_RESULT_DAMAGE, v = damage, over = 0, n = 1,
                    name = name, icon = icon, src = DoesKillingAttackHaveAttacker(i) and GetKillingAttackerInfo(i) or "",
                    st = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_STAMINA) }
                break
            end
        end
    end
    local cut = deathT - sv.deathRecapTrim * 1000
    while events[1] and events[1].t < cut do table.remove(events, 1) end
    if #events > max then table.remove(events, 1) end

    -- The list's HP needs updates back to its first line, the chart's back 10s.
    local first = zo_min(deathT - CHART_MS, events[1] and events[1].t or deathT)
    ZO_ClearTable(ring)
    head = 0

    local names = PlayerNames()
    for _, e in ipairs(events) do
        e.at = names[Key(e.src)]
        e.t = e.t - deathT
    end

    -- Every health update from first on, plus the last one before it for the opening HP.
    local samples, before = {}, nil
    for k = 1, HP_LOG_SIZE do
        local i = (hpHead + k - 1) % HP_LOG_SIZE + 1   -- oldest first
        local t = hpT[i]
        if t and t <= deathT + LATE_MS then
            local s = string.format("%d:%d", t - deathT, hpV[i])
            if t < first then before = s else samples[#samples + 1] = s end
        end
    end
    if before then table.insert(samples, 1, before) end
    -- SavedVariables save a string over 2000 characters as nil; a long fight's log runs past that.
    local log, hp = table.concat(samples, ","), {}
    for i = 1, #log, 1024 do hp[#hp + 1] = log:sub(i, i + 1023) end

    local ids, names, seenId = {}, {}, {}
    for slot, id in pairs(debuffs) do
        if not seenId[id] then
            local n = #ids + 1
            ids[n], names[n], seenId[id] = id, debuffNames[slot], true
        end
    end

    local history = History()
    table.insert(history, 1, {
        label  = string.format("%s %s", GetDateStringFromTimestamp(GetTimeStamp()), GetTimeString()),
        events = events,
        hp     = hp,
        maxHp  = hpMax,
        debuffs = ids,
        debuffNames = names,
    })
    for i = #history, sv.deathRecapMaxDeaths + 1, -1 do history[i] = nil end

    BuildFrame()
    RefreshDeaths()
    if sv.deathRecapShowOnDeath then SetShown(true) end
end

local function OnDeath()
    local deathT = GetGameTimeMilliseconds()
    zo_callLater(function() Snapshot(deathT) end, KILL_INFO_MS)
end

local function OnAlive()
    ZO_ClearTable(debuffs)
    ZO_ClearTable(debuffNames)
    if not SV().deathRecapHideOnRevive then return end
    EM:RegisterForUpdate(NS_HIDE, SV().deathRecapHideDelay * 1000, function() SetShown(false) end)
end

local function OnCombatState(_, inCombat)
    if inCombat then
        combatStart = GetGameTimeMilliseconds()
        if shown and SV().deathRecapHideInCombat then
            hiddenByCombat = true
            SetShown(false)
        end
    else
        if hiddenByCombat and SV().deathRecapShowAfterCombat then SetShown(true) end
        hiddenByCombat = false
    end
end

function CW.ToggleDeathRecap()
    if not SV().deathRecapEnabled then return end
    BuildFrame()
    SetShown(not shown)
end

function UI.SetDeathRecapPlacementMode(on)
    placementRequested = on == true
    if on and SV().deathRecapEnabled then BuildFrame() end
    ApplyVisibility()
end
CW.RegisterHudWidget(UI.SetDeathRecapPlacementMode, ApplyVisibility, "deathRecap")

-- Idempotent: settings call it on every change.
function CW.UpdateDeathRecap()
    local sv = SV()
    -- The account-wide list this replaced mixed every character's deaths.
    sv.deathRecaps = nil
    local history = History()
    for i = #history, sv.deathRecapMaxDeaths + 1, -1 do history[i] = nil end
    for _, event in ipairs({ EVENT_COMBAT_EVENT, EVENT_POWER_UPDATE, EVENT_PLAYER_DEAD, EVENT_PLAYER_ALIVE,
                             EVENT_PLAYER_COMBAT_STATE, EVENT_RETICLE_TARGET_CHANGED, EVENT_EFFECT_CHANGED }) do
        EM:UnregisterForEvent(NS, event)
    end

    if not sv.deathRecapEnabled then
        ZO_ClearTable(ring)
        head = 0
        SetShown(false)
        return
    end

    EM:RegisterForEvent(NS, EVENT_COMBAT_EVENT, OnCombat)
    EM:AddFilterForEvent(NS, EVENT_COMBAT_EVENT, REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
        REGISTER_FILTER_IS_ERROR, false)
    EM:RegisterForEvent(NS, EVENT_POWER_UPDATE, OnHealth)
    EM:AddFilterForEvent(NS, EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG, "player",
        REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
    EM:RegisterForEvent(NS, EVENT_PLAYER_DEAD, OnDeath)
    EM:RegisterForEvent(NS, EVENT_PLAYER_ALIVE, OnAlive)
    EM:RegisterForEvent(NS, EVENT_PLAYER_COMBAT_STATE, OnCombatState)
    EM:RegisterForEvent(NS, EVENT_RETICLE_TARGET_CHANGED, OnReticle)
    EM:RegisterForEvent(NS, EVENT_EFFECT_CHANGED, OnEffect)
    EM:AddFilterForEvent(NS, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")

    if frame then
        UI.ApplyDeathRecapStyle()
        RefreshDeaths()   -- re-renders too: text size and stamina threshold live in the lines
        ApplyVisibility()
    end
end

-- Here, not in Settings.lua, so the standalone build ships it too.
-- Every option re-runs CW.UpdateDeathRecap, which is idempotent.
function CW.DeathRecapOptions()
    local function Off() return not SV().deathRecapEnabled end
    local function Option(kind, name, tooltip, key, extra)
        local o = {
            type     = kind,
            name     = name,
            tooltip  = tooltip,
            getFunc  = function() return SV()[key] end,
            setFunc  = function(v) SV()[key] = v; CW.UpdateDeathRecap() end,
            disabled = Off,
            default  = CW.defaults[key],
        }
        for k, v in pairs(extra or {}) do o[k] = v end
        return o
    end
    return {
        {
            type = "description",
            text = "The hits and heals before each death, with your health and attackers' @names. Toggle it with the keybind under Controls.",
        },
        {
            type = "description",
            text = ZO_ERROR_COLOR:Colorize("Shown beside this page while it's open; it returns to its spot on close."),
        },
        Option("checkbox", "Death recap", "Record deaths and show the recap.", "deathRecapEnabled",
            { disabled = false }),
        Option("slider", "Saved events", "Hits and heals kept per death.", "deathRecapMaxEvents",
            { min = 5, max = 100, step = 1 }),
        Option("slider", "Trim to", "Seconds kept before the killing hit.", "deathRecapTrim",
            { min = 5, max = 30, step = 1 }),
        Option("slider", "Saved deaths", "Deaths kept per character.", "deathRecapMaxDeaths",
            { min = 1, max = 30, step = 1 }),
        Option("checkbox", "Lock window", "Prevent moving and resizing.", "deathRecapLocked"),
        Option("slider", "Background opacity", "0 shows only the text.", "deathRecapOpacity",
            { min = 0, max = 100, step = 5 }),
        Option("slider", "Text size", nil, "deathRecapFontSize",
            { min = 10, max = 32, step = 1 }),
        Option("slider", "Health chart height", "0 hides it.", "deathRecapChartHeight",
            { min = 0, max = 200, step = 10 }),
        Option("checkbox", "Show on death", "Open the recap when you die.", "deathRecapShowOnDeath"),
        Option("checkbox", "Hide on revive", "Close the recap after you revive.", "deathRecapHideOnRevive"),
        Option("slider", "Hide delay on revive", "Seconds before it closes.", "deathRecapHideDelay",
            { min = 0, max = 30, step = 1,
              disabled = function() return Off() or not SV().deathRecapHideOnRevive end }),
        Option("checkbox", "Hide in combat", "Close the recap when combat starts.", "deathRecapHideInCombat"),
        Option("checkbox", "Show again after combat", "Reopen it if combat closed it.", "deathRecapShowAfterCombat",
            { disabled = function() return Off() or not SV().deathRecapHideInCombat end }),
        Option("slider", "Stamina threshold", "Show stamina below this; 0 always.", "deathRecapStamina",
            { min = 0, max = 80000, step = 1000 }),
    }
end
