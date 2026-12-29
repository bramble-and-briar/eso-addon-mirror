-- CombatStatMonitorLog.lua (v1.3.2)
-- 戦闘シート: 直前の戦闘のまとめ、前回との比較、最大バースト、キル/デス、デス直前5秒の記録

local SM = CombatStatMonitor
local EM = EVENT_MANAGER
local WM = WINDOW_MANAGER

local LABEL_FACE = "$(GAMEPAD_MEDIUM_FONT)"
local function FontOf(face, size)
    return string.format("%s|%d|soft-shadow-thick", face, size)
end

local NS = "CombatStatMonitor_Log"

SM.LogDefaults = {
    sheetRecord = true,
    logKdScope = 1,    -- 1=通算(ログイン中) 2=1試合ごと
    logKdPvpOnly = true,
}

local sv
local S = {}
-- 3秒間の最大ダメージ(与/受)
local BURST_MS = 3000
local function NewBurst() return { q = {}, head = 1, tail = 0, sum = 0, max = 0 } end
local function AddBurst(b, v)
    local now = GetGameTimeMilliseconds()
    b.tail = b.tail + 1
    b.q[b.tail] = { t = now, amt = v }
    b.sum = b.sum + v
    while b.q[b.head].t <= now - BURST_MS do
        b.sum = b.sum - b.q[b.head].amt
        b.q[b.head] = nil
        b.head = b.head + 1
    end
    if b.sum > b.max then b.max = b.sum end
end
local HITS_MAX = 200
local hits, hitPos = {}, 0        -- デス直前の記録用(受けたダメージ)
local fights = {}                 -- 新しい順(最大4: 表示3戦+比較用1)
local viewIdx = 1
local heals, healPos = {}, 0      -- デス直前の回復量用
local lastDeath                   -- 次に倒されるまで残す
local fightPending, fightToken = false, 0
local sheet
local KD = { killsTotal = 0, deathsTotal = 0, killsMatch = 0, deathsMatch = 0 }
local victims = {}                -- 直近で倒した相手(新しい順)
local seenKill = {}
local feed = { got = 0, mine = 0 }
local KIND = {}
local reg = { out = false, inn = false, dead = false, kill = false }
local deathEventUsed
local combatNow = false
local lastZone

local function ResetStats()
    S.dmgOut, S.dmgIn, S.dot, S.healOut, S.healIn = 0, 0, 0, 0, 0
    S.hits, S.crits, S.maxHit = 0, 0, 0
    S.start, S.stop = nil, nil
    S.skillOut, S.skillIn = {}, {}
    S.saved = false
    S.death = nil
    S.burstOut, S.burstIn = NewBurst(), NewBurst()
    S.kills = 0
end
ResetStats()

local function AddKind(name, kind)
    local v = _G[name]
    if v ~= nil then KIND[v] = kind end
end
AddKind("ACTION_RESULT_DAMAGE", "dmg")
AddKind("ACTION_RESULT_CRITICAL_DAMAGE", "dmgc")
AddKind("ACTION_RESULT_DOT_TICK", "dot")
AddKind("ACTION_RESULT_DOT_TICK_CRITICAL", "dotc")
AddKind("ACTION_RESULT_BLOCKED_DAMAGE", "blk")   -- ブロックして通ったダメージ
AddKind("ACTION_RESULT_HEAL", "heal")
AddKind("ACTION_RESULT_CRITICAL_HEAL", "heal")
AddKind("ACTION_RESULT_HOT_TICK", "heal")
AddKind("ACTION_RESULT_HOT_TICK_CRITICAL", "heal")

local PLAYER = _G.COMBAT_UNIT_TYPE_PLAYER

local function FormatNumber(v)
    local n = math.floor(v + 0.5)
    if type(ZO_CommaDelimitNumber) == "function" then return ZO_CommaDelimitNumber(n) end
    return tostring(n)
end

---------------------------------------------------------------------------
-- 集計
---------------------------------------------------------------------------
local function KdActive()
    if not sv.logKdPvpOnly then return true end
    if type(IsPlayerInAvAWorld) == "function" and IsPlayerInAvAWorld() then return true end
    if type(IsActiveWorldBattleground) == "function" and IsActiveWorldBattleground() then return true end
    return false
end

local function Touch()
    if not S.start then S.start = GetGameTimeMilliseconds() end
end

local function SkillName(abilityName, abilityId)
    if type(abilityName) == "string" and abilityName ~= "" then return abilityName end
    if abilityId and type(GetAbilityName) == "function" then
        local n = GetAbilityName(abilityId)
        if n and n ~= "" then return n end
    end
    return "不明"
end

-- eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType,
-- sourceName, sourceType, targetName, targetType, hitValue
local function OnCombatOut(_, result, _, abilityName, _, _, _, sourceType, _, targetType, hitValue, _, _, _, _, _, abilityId)
    if PLAYER and sourceType ~= PLAYER then return end
    local kind = KIND[result]
    if not kind then return end
    local selfTarget = PLAYER ~= nil and targetType == PLAYER
    if not hitValue or hitValue <= 0 then return end
    if kind == "heal" then
        Touch()
        S.healOut = S.healOut + hitValue
        return
    end
    if selfTarget then return end
    Touch()
    S.dmgOut = S.dmgOut + hitValue
    -- ブロックされた分はクリ判定が分からないので、クリ率と最大ヒットには入れない
    if kind ~= "blk" then
        S.hits = S.hits + 1
        if kind == "dmgc" or kind == "dotc" then S.crits = S.crits + 1 end
        if hitValue > S.maxHit then S.maxHit = hitValue end
    end
    AddBurst(S.burstOut, hitValue)
    local n = SkillName(abilityName, abilityId)
    S.skillOut[n] = (S.skillOut[n] or 0) + hitValue
end

local function OnCombatIn(_, result, _, abilityName, _, _, sourceName, _, _, targetType, hitValue, _, _, _, _, _, abilityId)
    if PLAYER and targetType ~= PLAYER then return end
    local kind = KIND[result]
    if not kind then return end
    if not hitValue or hitValue <= 0 then return end
    Touch()
    if kind == "heal" then
        S.healIn = S.healIn + hitValue
        healPos = healPos % HITS_MAX + 1
        local h = heals[healPos]
        if not h then
            h = {}
            heals[healPos] = h
        end
        h.t, h.amt = GetGameTimeMilliseconds(), hitValue
    else
        S.dmgIn = S.dmgIn + hitValue
        AddBurst(S.burstIn, hitValue)
        local n = SkillName(abilityName, abilityId)
        S.skillIn[n] = (S.skillIn[n] or 0) + hitValue
        hitPos = hitPos % HITS_MAX + 1
        local h = hits[hitPos]
        if not h then
            h = {}
            hits[hitPos] = h
        end
        h.t, h.name, h.amt = GetGameTimeMilliseconds(), n, hitValue
        h.src = (type(sourceName) == "string" and sourceName ~= "") and sourceName or "不明"
    end
end

local function Top(map, count)
    local list = {}
    for name, amt in pairs(map) do list[#list + 1] = { name = name, amt = amt } end
    table.sort(list, function(a, b)
        if a.amt == b.amt then return a.name < b.name end
        return a.amt > b.amt
    end)
    for i = #list, count + 1, -1 do list[i] = nil end
    return list
end

-- 死亡の直後に届くダメージも拾えるよう、少し待ってから直前5秒をまとめる
local function SaveDeath(death, at)
    local map, total, finalHit = {}, 0, nil
    for _, h in pairs(hits) do
        if h.t >= at - 5000 and h.t <= at + 300 then
            local key = h.src .. "\1" .. h.name
            local e = map[key]
            if not e then
                e = { src = h.src, name = h.name, amt = 0 }
                map[key] = e
            end
            e.amt = e.amt + h.amt
            total = total + h.amt
            if not finalHit or h.t > finalHit.t or (h.t == finalHit.t and h.amt > finalHit.amt) then
                finalHit = { t = h.t, src = h.src, name = h.name, amt = h.amt }
            end
        end
    end
    local list = {}
    for _, e in pairs(map) do list[#list + 1] = e end
    table.sort(list, function(a, b) return a.amt > b.amt end)
    local healed = 0
    for _, h in pairs(heals) do
        if h.t >= at - 5000 and h.t <= at + 300 then healed = healed + h.amt end
    end
    death.heal = healed
    heals, healPos = {}, 0
    death.total, death.top, death.final = total, { list[1], list[2], list[3] }, finalHit
    hits, hitPos = {}, 0
    lastDeath = death
    if SM.SheetRefresh then SM.SheetRefresh() end
end

local function OnDeath()
    local at = GetGameTimeMilliseconds()
    -- 表示する戦闘に属するデスだけを結び付ける(戦闘終了の直後に届く場合も含む)
    if sv.sheetRecord and (combatNow or fightPending) then
        local death = { total = 0, top = {},
            time = type(GetTimeString) == "function" and GetTimeString():sub(1, 5) or "" }
        S.death = death
        zo_callLater(function() SaveDeath(death, at) end, 300)
    end
    if KdActive() then
        KD.deathsTotal = KD.deathsTotal + 1
        KD.deathsMatch = KD.deathsMatch + 1
    end
end

-- 戦闘結果をシート用に残す。10秒未満は、倒された戦闘かキルした戦闘だけ残す
local function SaveFight()
    fightPending = false
    if not sv.sheetRecord or S.saved or not S.start or not S.stop then return end
    local sec = math.max(1, (S.stop - S.start) / 1000)
    if not S.death and S.kills == 0 then
        if sec < 10 or S.dmgOut + S.dmgIn + S.healOut + S.healIn <= 0 then return end
    end
    S.saved = true
    viewIdx = 1
    table.insert(fights, 1, {
        clock = type(GetTimeString) == "function" and GetTimeString():sub(1, 5) or "",
        sec = sec, dmgOut = S.dmgOut, dps = S.dmgOut / sec, dmgIn = S.dmgIn, taken = S.dmgIn / sec,
        maxHit = S.maxHit, hits = S.hits, crits = S.crits,
        healOut = S.healOut, healIn = S.healIn,
        topOut = Top(S.skillOut, 3), topIn = Top(S.skillIn, 3), death = S.death,
        burstOut = S.burstOut.max, burstIn = S.burstIn.max, kills = S.kills,
    })
    fights[5] = nil
    if SM.SheetRefresh then SM.SheetRefresh() end
end

-- PvPキル通知。名前の引数順は報告に揺れがあるため、2つとも照合する
local function OnKillFeed(_, _, k1, k2, _, _, v1, v2)
    feed.got = feed.got + 1
    local function Plain(n)
        if type(n) ~= "string" or n == "" then return nil end
        if type(zo_strformat) == "function" then return zo_strformat("<<1>>", n) end
        return n
    end
    local acc = Plain(type(GetUnitDisplayName) == "function" and GetUnitDisplayName("player"))
    local char = Plain(type(GetUnitName) == "function" and GetUnitName("player"))
    local function IsMe(n)
        n = Plain(n)
        return n ~= nil and (n == acc or n == char)
    end
    if not (IsMe(k1) or IsMe(k2)) or IsMe(v1) or IsMe(v2) then return end
    local a, b = Plain(v1), Plain(v2)
    local name = a or b or "不明"
    if b and b:sub(1, 1) == "@" then name = b end
    if a and a:sub(1, 1) == "@" then name = a end
    -- 同じキルが2回届くことがあるので、5秒以内の同じ相手は数えない
    local now = GetGameTimeMilliseconds()
    if seenKill[name] and now - seenKill[name] < 5000 then return end
    seenKill[name] = now
    feed.mine = feed.mine + 1
    KD.killsTotal = KD.killsTotal + 1
    KD.killsMatch = KD.killsMatch + 1
    table.insert(victims, 1, name)
    victims[4] = nil
    -- この戦闘のキルとして数える(戦闘終了の直後に届く場合も含む)
    if combatNow or fightPending then S.kills = S.kills + 1 end
    if SM.SheetRefresh then SM.SheetRefresh() end
end

local function OnDeathState(_, unitTag, isDead)
    if unitTag == "player" and isDead then OnDeath() end
end

---------------------------------------------------------------------------
-- イベントの登録(必要な時だけ)
---------------------------------------------------------------------------
local function UpdateRegistration()
    local rec = sv.sheetRecord
    local wantOut, wantKill, wantIn, wantDead = rec, rec, rec, rec

    if wantOut and not reg.out then
        local ns = NS .. "_Out"
        EM:RegisterForEvent(ns, EVENT_COMBAT_EVENT, OnCombatOut)
        if _G.REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE and PLAYER then
            EM:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, PLAYER)
        end
        reg.out = true
    elseif not wantOut and reg.out then
        EM:UnregisterForEvent(NS .. "_Out", EVENT_COMBAT_EVENT)
        reg.out = false
    end

    if wantKill and not reg.kill and _G.EVENT_PVP_KILL_FEED_DEATH then
        EM:RegisterForEvent(NS .. "_Kill", EVENT_PVP_KILL_FEED_DEATH, OnKillFeed)
        reg.kill = true
    elseif not wantKill and reg.kill then
        EM:UnregisterForEvent(NS .. "_Kill", EVENT_PVP_KILL_FEED_DEATH)
        reg.kill = false
    end

    if wantIn and not reg.inn then
        local ns = NS .. "_In"
        EM:RegisterForEvent(ns, EVENT_COMBAT_EVENT, OnCombatIn)
        if _G.REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE and PLAYER then
            EM:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, PLAYER)
        end
        reg.inn = true
    elseif not wantIn and reg.inn then
        EM:UnregisterForEvent(NS .. "_In", EVENT_COMBAT_EVENT)
        reg.inn = false
    end

    if wantDead and not reg.dead then
        if _G.EVENT_PLAYER_DEAD then
            deathEventUsed = EVENT_PLAYER_DEAD
            EM:RegisterForEvent(NS .. "_Dead", deathEventUsed, OnDeath)
        elseif _G.EVENT_UNIT_DEATH_STATE_CHANGED then
            deathEventUsed = EVENT_UNIT_DEATH_STATE_CHANGED
            EM:RegisterForEvent(NS .. "_Dead", deathEventUsed, OnDeathState)
        end
        reg.dead = deathEventUsed ~= nil
    elseif not wantDead and reg.dead then
        EM:UnregisterForEvent(NS .. "_Dead", deathEventUsed)
        reg.dead = false
    end
end

local function OnCombatState(_, inCombat)
    if not sv.sheetRecord then return end
    local now = GetGameTimeMilliseconds()
    if inCombat then
        if fightPending then SaveFight() end
        fightToken = fightToken + 1
        -- 戦闘前の回復などで開始時刻が早まらないようにする
        if S.stop or not S.start or now - S.start > 2000 then ResetStats() end
        combatNow = true
        S.start = S.start or now
        S.stop = nil
    else
        combatNow = false
        S.stop = now
        -- 直後に届くデス通知を待ってから記録する
        fightPending = true
        fightToken = fightToken + 1
        local token = fightToken
        zo_callLater(function()
            if token == fightToken then SaveFight() end
        end, 1000)
    end
end

local function OnActivated()
    -- 試合/ゾーンが変わったら1試合ごとのキルデスをリセット
    local zone
    if type(GetUnitZoneIndex) == "function" and type(GetZoneId) == "function" then
        local ok, z = pcall(function() return GetZoneId(GetUnitZoneIndex("player")) end)
        if ok then zone = z end
    end
    local bg = type(IsActiveWorldBattleground) == "function" and IsActiveWorldBattleground()
    if zone ~= lastZone or bg then
        KD.killsMatch, KD.deathsMatch = 0, 0
    end
    lastZone = zone
    if type(IsUnitInCombat) == "function" then combatNow = IsUnitInCombat("player") and true or false end
end

---------------------------------------------------------------------------
-- 戦闘シート(設定画面の上に重ねて表示)
---------------------------------------------------------------------------
local BLUE, RED = { 0.35, 0.70, 1.00 }, { 1.00, 0.42, 0.42 }
local GREEN, WHITE, GRAY = { 0.40, 1.00, 0.50 }, { 1, 1, 1 }, { 0.70, 0.70, 0.74 }

local function Clean(name)
    if type(zo_strformat) == "function" then return zo_strformat("<<1>>", name) end
    return name
end

local function Color(label, c) label:SetColor(c[1], c[2], c[3], 1) end

local function CreateSheet()
    sheet = { count = 0 }
    local root = WM:CreateTopLevelWindow("CombatStatMonitorSheet")
    root:SetHidden(true)
    root:SetMouseEnabled(false)
    root:SetDimensions(960, 715)
    root:SetAnchor(RIGHT, GuiRoot, RIGHT, -30, 0)
    root:SetDrawLayer(DL_OVERLAY)
    root:SetDrawTier(DT_HIGH)
    root:SetDrawLevel(100)
    sheet.root = root

    local function Box(name, x, y, w, h, r, g, b, a, level)
        local c = WM:CreateControl("CombatStatMonitorSheet" .. name, root, CT_TEXTURE)
        c:SetDimensions(w, h)
        c:SetAnchor(TOPLEFT, root, TOPLEFT, x, y)
        c:SetColor(r, g, b, a)
        c:SetDrawLevel(level)
        return c
    end
    local function Label(name, x, y, w, h, size, color, align)
        local c = WM:CreateControl("CombatStatMonitorSheet" .. name, root, CT_LABEL)
        c:SetFont(FontOf(LABEL_FACE, size))
        c:SetDimensions(w, h)
        c:SetAnchor(TOPLEFT, root, TOPLEFT, x, y)
        Color(c, color or WHITE)
        if align then c:SetHorizontalAlignment(align) end
        c:SetDrawLevel(103)
        return c
    end
    local function Row(name, x, y, color)
        local r = {}
        r.name = Label(name .. "N", x, y, 330, 28, 22)
        r.name:SetMaxLineCount(1)
        if _G.TEXT_WRAP_MODE_ELLIPSIS then r.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end
        r.value = Label(name .. "V", x + 338, y, 110, 28, 22, WHITE, TEXT_ALIGN_RIGHT)
        r.back = Box(name .. "B", x, y + 29, 448, 5, 1, 1, 1, 0.12, 101)
        r.bar = Box(name .. "F", x, y + 29, 1, 5, color[1], color[2], color[3], 1, 102)
        return r
    end
    local function Header(name, x, y, color)
        local h = Label(name, x, y, 448, 30, 24, color)
        Box(name .. "Line", x, y + 31, 448, 2, color[1], color[2], color[3], 0.8, 101)
        return h
    end

    Box("BG", 0, 0, 960, 715, 0.02, 0.02, 0.05, 0.96, 100)
    Label("Title", 24, 12, 300, 40, 30):SetText("戦闘シート")
    sheet.clock = Label("Clock", 336, 18, 600, 32, 22, GRAY, TEXT_ALIGN_RIGHT)
    sheet.sub = Label("Sub", 24, 54, 900, 28, 20, GRAY)
    sheet.bannerBg = Box("BannerBG", 24, 86, 912, 38, 0.55, 0.08, 0.08, 0.9, 101)
    sheet.banner = Label("Banner", 36, 90, 890, 30, 24)
    sheet.banner:SetMaxLineCount(1)

    local function Card(name, x, title, color)
        Box(name .. "BG", x, 132, 448, 114, 1, 1, 1, 0.07, 101)
        Label(name .. "T", x + 14, 138, 420, 26, 20, color):SetText(title)
        local card = {
            value = Label(name .. "V", x + 14, 160, 420, 52, 42),
            diff = Label(name .. "D", x + 14, 214, 420, 28, 20, GRAY),
        }
        return card
    end
    sheet.dps = Card("Dps", 24, "平均DPS", BLUE)
    sheet.taken = Card("Taken", 496, "被ダメ (1秒あたり)", RED)

    Header("OutH", 24, 256, BLUE):SetText("与えた上位3")
    Header("InH", 496, 256, RED):SetText("受けた上位3")
    sheet.out, sheet.inn, sheet.dead = {}, {}, {}
    for i = 1, 3 do
        local y = 296 + (i - 1) * 46
        sheet.out[i] = Row("Out" .. i, 24, y, BLUE)
        sheet.inn[i] = Row("In" .. i, 496, y, RED)
    end
    Header("EtcH", 24, 440, WHITE):SetText("そのほか")
    sheet.etc = Label("Etc", 24, 480, 448, 180, 23)
    sheet.deadH = Header("DeadH", 496, 440, RED)
    sheet.final = Label("Final", 496, 478, 448, 56, 22, RED)
    for i = 1, 3 do sheet.dead[i] = Row("Dead" .. i, 496, 538 + (i - 1) * 42, RED) end
    sheet.victims = Label("Victims", 24, 676, 912, 30, 22, GREEN)
    sheet.victims:SetMaxLineCount(1)
    if _G.TEXT_WRAP_MODE_ELLIPSIS then sheet.victims:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end
end

local function SetRow(r, entry, text, total)
    local show = entry ~= nil
    r.name:SetHidden(not show)
    r.value:SetHidden(not show)
    r.back:SetHidden(not show)
    r.bar:SetHidden(not show)
    if not show then return end
    local rate = total > 0 and math.min(1, entry.amt / total) or 0
    r.name:SetText(text)
    r.value:SetText(FormatNumber(entry.amt))
    r.bar:SetWidth(math.max(1, math.floor(448 * rate)))
end

-- higherIsBetter: DPSは増えれば改善、被ダメは減れば改善
local function SetDiff(label, now, before, higherIsBetter, tail)
    local text, color = "前回の記録なし", GRAY
    if before then
        local v = math.floor(now - before + 0.5)
        if v == 0 then
            text = "前回と同じ"
        else
            local better = (v > 0) == higherIsBetter
            text = (better and "改善" or "悪化") .. "  前回より " .. (v > 0 and "+" or "-") .. FormatNumber(math.abs(v))
            color = better and GREEN or RED
        end
    end
    label:SetText(text .. tail)
    Color(label, color)
end

local function ClockText()
    local t = "--:--"
    if type(GetTimeString) == "function" then
        local s = GetTimeString()
        t = (s and s:match("^(%d+:%d+)")) or s or t
    end
    local m = math.floor(GetGameTimeMilliseconds() / 60000)
    return string.format("現在 %s    プレイ時間 %d時間%02d分", t, math.floor(m / 60), m % 60)
end

function SM.SheetRefresh()
    if not sheet or sheet.root:IsHidden() then return end
    if viewIdx > math.max(1, math.min(3, #fights)) then viewIdx = 1 end
    local f, p = fights[viewIdx], fights[viewIdx + 1]
    sheet.clock:SetText(ClockText())
    local WHICH = { "直前の戦闘", "1つ前の戦闘", "2つ前の戦闘" }
    local sub = f and string.format("%s (%d/%d)  %s  %.0f秒    切替: /csm 1〜3", WHICH[viewIdx], viewIdx,
        math.min(3, #fights), f.clock, f.sec) or "戦闘の記録はまだありません"
    if f and f.kills > 0 then sub = sub .. "    この戦闘のキル " .. f.kills end
    if not sv.sheetRecord then sub = sub .. "  (記録はOFFです)" end
    sheet.sub:SetText(sub)

    if f then
        sheet.dps.value:SetText(FormatNumber(f.dps))
        sheet.taken.value:SetText(FormatNumber(f.taken))
        SetDiff(sheet.dps.diff, f.dps, p and p.dps, true, "    合計 " .. FormatNumber(f.dmgOut))
        SetDiff(sheet.taken.diff, f.taken, p and p.taken, false, "    合計 " .. FormatNumber(f.dmgIn))
    else
        for _, card in ipairs({ sheet.dps, sheet.taken }) do
            card.value:SetText("--")
            card.diff:SetText("")
        end
    end

    for i = 1, 3 do
        local o = f and f.topOut[i]
        SetRow(sheet.out[i], o, o and Clean(o.name), f and f.dmgOut or 0)
        local n = f and f.topIn[i]
        SetRow(sheet.inn[i], n, n and Clean(n.name), f and f.dmgIn or 0)
    end

    local k, dd = KD.killsTotal, KD.deathsTotal
    if sv.logKdScope == 2 then k, dd = KD.killsMatch, KD.deathsMatch end
    sheet.etc:SetText(table.concat({
        "最大ヒット  " .. (f and FormatNumber(f.maxHit) or "--"),
        "3秒最大  与 " .. (f and FormatNumber(f.burstOut) or "--") .. " / 被 " .. (f and FormatNumber(f.burstIn) or "--"),
        "実測クリ率  " .. ((f and f.hits > 0)
            and string.format("%.1f%% (%d/%d)", f.crits / f.hits * 100, f.crits, f.hits) or "--"),
        "回復した  " .. (f and FormatNumber(f.healOut) or "--"),
        "回復された  " .. (f and FormatNumber(f.healIn) or "--"),
        "キル / デス  " .. k .. " / " .. dd .. "  (" .. string.format("%.1f", dd > 0 and k / dd or k) .. ")",
    }, "\n"))

    sheet.victims:SetText("直近で倒した相手  " .. (#victims > 0 and table.concat(victims, " / ") or "なし"))

    local x
    if viewIdx == 1 then x = lastDeath else x = f and f.death end
    local last = x and x.final
    sheet.banner:SetHidden(not x)
    sheet.bannerBg:SetHidden(not x)
    if x then
        -- 表示中の戦闘より前のデスは、そうと分かるように出す
        local older = f ~= nil and x ~= f.death
        sheet.banner:SetText((older and "以前の戦闘で倒された " or "倒された ") .. x.time .. (last and (": " .. Clean(last.src) .. " の " .. Clean(last.name)) or ""))
        sheet.deadH:SetText("直前5秒 受 " .. FormatNumber(x.total) .. " / 回復 " .. FormatNumber(x.heal or 0))
        sheet.final:SetText(last and ("最後の一撃  " .. Clean(last.src) .. "\n" .. Clean(last.name)
            .. "  " .. FormatNumber(last.amt)) or "ダメージの記録なし")
    else
        sheet.deadH:SetText("デス直前5秒")
        sheet.final:SetText("デスの記録なし")
    end
    for i = 1, 3 do
        local e = x and x.top[i]
        SetRow(sheet.dead[i], e, e and (Clean(e.src) .. ": " .. Clean(e.name)), x and x.total or 0)
    end
end

local WATCH = "CombatStatMonitor_SheetWatch"
local sheetByCmd, wasFighting = false, false

function SM.SheetHide()
    EM:UnregisterForUpdate(WATCH)
    sheetByCmd = false
    if sheet then sheet.root:SetHidden(true) end
end

-- HUD復帰・設定画面を閉じた時に閉じるのは、設定画面のボタンで開いたシートだけ
function SM.SheetHideFromScene()
    if not sheetByCmd then SM.SheetHide() end
end

local function SheetToggle()
    if SM.ProfileHide then SM.ProfileHide() end
    if not sheet then CreateSheet() end
    if sheetByCmd then SM.SheetHide() end
    if not sheet.root:IsHidden() then return SM.SheetHide() end
    sheet.root:SetHidden(false)
    SM.SheetRefresh()
end

local function Fighting()
    return IsUnitInCombat("player") and not IsUnitDead("player")
end

local function HudShowing()
    return (HUD_SCENE and HUD_SCENE:IsShowing()) or (HUD_UI_SCENE and HUD_UI_SCENE:IsShowing())
end

-- コマンドで開いた間の監視: 戦闘開始で閉じる。HUD以外の画面では隠すだけで、戻ったら再表示
local function Watch()
    local fighting = Fighting()
    if fighting and not wasFighting then return SM.SheetHide() end
    wasFighting = fighting
    local hide = not HudShowing()
    if sheet.root:IsHidden() ~= hide then
        sheet.root:SetHidden(hide)
        if not hide then SM.SheetRefresh() end
    end
end

local function SheetNext()
    if #fights < 2 then return end
    viewIdx = viewIdx % math.min(3, #fights) + 1
    SM.SheetRefresh()
end

local function SheetCommand(args)
    args = tostring(args or ""):lower():gsub("%s", "")
    if args == "p" then
        SM.SheetHide()
        if SM.ProfileCommand then SM.ProfileCommand() end
        return
    end
    if SM.ProfileHide then SM.ProfileHide() end
    local n = tonumber(args)
    if n then
        n = math.floor(n)
        if n < 1 or n > 3 or n > math.max(1, #fights) then
            d("[CombatStatMonitor] その戦闘の記録はありません")
            return
        end
        viewIdx = n
        if sheetByCmd then return SM.SheetRefresh() end
    elseif sheetByCmd then
        return SM.SheetHide()
    end
    if Fighting() then
        d("[CombatStatMonitor] 戦闘中はシートを開けません")
        return
    end
    if not sheet then CreateSheet() end
    if not n then viewIdx = 1 end
    sheetByCmd, wasFighting = true, false
    EM:RegisterForUpdate(WATCH, 250, Watch)
    Watch()
    SM.SheetRefresh()
end

local resetAt
function SM.SheetMenuOptions()
    local SCOPE_CHOICES = { "通算 (ログイン中)", "1試合ごと" }
    return {
        { type = "header", name = "戦闘シート" },
        { type = "button", name = "戦闘シートを表示 / 閉じる", func = SheetToggle },
        { type = "button", name = "表示する戦闘を切替 (直近3戦)", func = SheetNext },
        {
            type = "checkbox", name = "戦闘シートの記録", tooltip = "OFFにすると記録しません",
            getFunc = function() return sv.sheetRecord end,
            setFunc = function(v)
                sv.sheetRecord = v
                UpdateRegistration()
                SM.SheetRefresh()
            end,
        },
        {
            type = "dropdown", name = "キル/デスの集計範囲", choices = SCOPE_CHOICES,
            getFunc = function() return SCOPE_CHOICES[sv.logKdScope] or SCOPE_CHOICES[1] end,
            setFunc = function(s) sv.logKdScope = SM.IndexOf(SCOPE_CHOICES, s); SM.SheetRefresh() end,
        },
        {
            type = "checkbox", name = "デスはPvPエリアのみ数える",
            getFunc = function() return sv.logKdPvpOnly end,
            setFunc = function(v) sv.logKdPvpOnly = v end,
        },
        {
            type = "button", name = "記録をリセット (シート・キルデス)",
            tooltip = "5秒以内に2回押すと消えます",
            func = function()
                local now = GetGameTimeMilliseconds()
                if not resetAt or now - resetAt > 5000 then
                    resetAt = now
                    d("[CombatStatMonitor] 5秒以内にもう一度押すと記録を消します")
                    return
                end
                resetAt = nil
                SM.LogReset()
                d("[CombatStatMonitor] 記録をリセットしました")
            end,
        },
    }
end

---------------------------------------------------------------------------
-- 外部(本体)から使う関数
---------------------------------------------------------------------------
function SM.LogReset()
    ResetStats()
    fights, viewIdx, lastDeath = {}, 1, nil
    heals, healPos = {}, 0
    victims, seenKill = {}, {}
    fightPending = false
    fightToken = fightToken + 1
    hits, hitPos = {}, 0
    SM.SheetRefresh()
    KD.killsTotal, KD.deathsTotal, KD.killsMatch, KD.deathsMatch = 0, 0, 0, 0
    SM.SheetRefresh()
end

function SM.LogDiag()
    local function ok(name) return _G[name] ~= nil and "OK" or "なし" end
    d("[戦闘記録] 結果種別: DAMAGE=" .. ok("ACTION_RESULT_DAMAGE")
        .. " CRIT=" .. ok("ACTION_RESULT_CRITICAL_DAMAGE")
        .. " DOT=" .. ok("ACTION_RESULT_DOT_TICK")
        .. " DOT_CRIT=" .. ok("ACTION_RESULT_DOT_TICK_CRITICAL")
        .. " HEAL=" .. ok("ACTION_RESULT_HEAL"))
    d("[キル通知] API=" .. ok("EVENT_PVP_KILL_FEED_DEATH") .. " 登録=" .. tostring(reg.kill)
        .. " 受信=" .. feed.got .. " 自分のキル=" .. feed.mine)
    d("[戦闘記録] 登録: 与=" .. tostring(reg.out) .. " 受=" .. tostring(reg.inn)
        .. " 死亡=" .. tostring(reg.dead) .. " / フィルタ: 与="
        .. tostring(_G.REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE ~= nil)
        .. " 受=" .. tostring(_G.REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE ~= nil))
    d("[戦闘記録] 今の値: 与=" .. tostring(S.dmgOut) .. " 受=" .. tostring(S.dmgIn)
        .. " 回復=" .. tostring(S.healOut) .. "/" .. tostring(S.healIn)
        .. " キル=" .. tostring(KD.killsTotal) .. " デス=" .. tostring(KD.deathsTotal))
    d("[戦闘シート] 記録=" .. tostring(sv.sheetRecord) .. " 戦闘数=" .. #fights
        .. " デス記録=" .. tostring(lastDeath and lastDeath.total))
end

---------------------------------------------------------------------------
-- 初期化(本体から呼ばれる)
---------------------------------------------------------------------------
function SM.LogInit()
    SLASH_COMMANDS["/csm"] = SheetCommand
    sv = SM.sv
    EM:RegisterForEvent(NS .. "_State", EVENT_PLAYER_COMBAT_STATE, OnCombatState)
    EM:RegisterForEvent(NS .. "_Activated", EVENT_PLAYER_ACTIVATED, OnActivated)
    UpdateRegistration()
end
