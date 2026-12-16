-- CombatStatMonitorLog.lua (v1.2.8)
-- 戦闘ログ枠: DPS(直近5秒) / 被ダメ(直近5秒) / キル・デス
-- 戦闘シート: 直前の戦闘のまとめ、前回との比較、デス直前5秒の記録(設定画面から開く)

local SM = CombatStatMonitor
local EM = EVENT_MANAGER
local WM = WINDOW_MANAGER

local ROW_W, ROW_H = 160, 54   -- 枠線なし
local GAP = 2   -- 枠線は無し。枠どうしの小さな隙間だけ
local LABEL_SCALE, VALUE_SCALE = 1, 1
-- 文字は大きさを直接指定し、枠に収まらない時だけその文字を小さくする
local VALUE_SIZE, LABEL_SIZE = 38, 17
local VALUE_FACE, LABEL_FACE = "$(GAMEPAD_BOLD_FONT)", "$(GAMEPAD_MEDIUM_FONT)"
local function FontOf(face, size)
    return string.format("%s|%d|soft-shadow-thick", face, size)
end
local function FitText(label, face, size, text, avail)
    label:SetFont(FontOf(face, size))
    label:SetText(text)
    local w = label:GetTextWidth() or 0
    if w > avail then
        label:SetFont(FontOf(face, math.max(12, math.floor(size * avail / w))))
    end
end

local NS = "CombatStatMonitor_Log"
local TICK = NS .. "_Tick"

SM.LogDefaults = {
    logEnabled = false,
    logDps = true, logDmgIn = true, logKd = true,
    sheetRecord = true,
    logTheme = 1,      -- 1=ROYAL CYBER 2=ミニマル 3=ネオン
    logLayout = 1,     -- 1=縦一列 2=2列
    logHold = 10,      -- 戦闘後に残す秒数(0=ずっと)
    logKdScope = 1,    -- 1=通算(ログイン中) 2=1試合ごと
    logKdPvpOnly = true,
    logScale = 100,
    logOpacity = 100,
}

local ITEMS = {
    { key = "dps",   show = "logDps",   name = { "DPS(直近5秒)", "DPS (5s)" },      color = { 0.20, 0.85, 1.00 } },
    { key = "dmgIn", show = "logDmgIn", name = { "被ダメ(直近5秒)", "Taken (5s)" }, color = { 1.00, 0.30, 0.30 } },
    { key = "kd",    show = "logKd",    name = { "キル / デス (比)", "Kills / Deaths (Ratio)" }, color = { 1.00, 0.85, 0.30 } },
}

local sv
local function LName(item)
    local pair = item.name
    if sv and sv.lang == 2 then return pair[2] end
    return pair[1]
end

local ui
local S = {}
local recent = {}
local recentIn = {}
for i = 1, 6 do
    recent[i] = { sec = 0, amt = 0 }
    recentIn[i] = { sec = 0, amt = 0 }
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
local Refresh                     -- 後で定義
local KIND = {}
local reg = { out = false, inn = false, dead = false, kill = false }
local deathEventUsed
local dirty = false
local tickRunning = false
local combatNow = false
local logHidden = true
local holdToken = 0
local previewOn = false
local lastZone

local function ResetStats()
    S.dmgOut, S.dmgIn, S.dot, S.healOut, S.healIn = 0, 0, 0, 0, 0
    S.hits, S.crits, S.maxHit = 0, 0, 0
    S.start, S.stop = nil, nil
    S.skillOut, S.skillIn = {}, {}
    S.saved = false
    S.death = nil
    for i = 1, 6 do
        recent[i].sec, recent[i].amt = 0, 0
        recentIn[i].sec, recentIn[i].amt = 0, 0
    end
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

local function AddRecent(buf, v)
    local sec = math.floor(GetGameTimeMilliseconds() / 1000)
    local slot = buf[(sec % 6) + 1]
    if slot.sec ~= sec then
        slot.sec = sec
        slot.amt = 0
    end
    slot.amt = slot.amt + v
end

local function RecentPerSec(buf, nowMs)
    local sec = math.floor(nowMs / 1000)
    local sum = 0
    for i = 1, 6 do
        local r = buf[i]
        if r.sec > sec - 5 and r.sec <= sec then sum = sum + r.amt end
    end
    return sum / 5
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
        dirty = true
        return
    end
    if selfTarget then return end
    Touch()
    S.dmgOut = S.dmgOut + hitValue
    S.hits = S.hits + 1
    if kind == "dmgc" or kind == "dotc" then S.crits = S.crits + 1 end
    if hitValue > S.maxHit then S.maxHit = hitValue end
    AddRecent(recent, hitValue)
    local n = SkillName(abilityName, abilityId)
    S.skillOut[n] = (S.skillOut[n] or 0) + hitValue
    dirty = true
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
        AddRecent(recentIn, hitValue)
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
    dirty = true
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
        dirty = true
    end
end

-- 戦闘結果をシート用に残す。10秒未満は、倒された戦闘だけ残す
local function SaveFight()
    fightPending = false
    if not sv.sheetRecord or S.saved or not S.start or not S.stop then return end
    local sec = math.max(1, (S.stop - S.start) / 1000)
    if not S.death then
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
    dirty = true
    if not combatNow and sv.logEnabled then Refresh() end
    if SM.SheetRefresh then SM.SheetRefresh() end
end

local function OnDeathState(_, unitTag, isDead)
    if unitTag == "player" and isDead then OnDeath() end
end

---------------------------------------------------------------------------
-- 表示
---------------------------------------------------------------------------
-- 左の列は左揃え、右の列は右揃え(ステータス枠と同じ文字位置)
local function AlignRow(r, right)
    if r.right == right then return end
    r.right = right
    r.name:ClearAnchors()
    r.value:ClearAnchors()
    if right then
        r.name:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        r.value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        r.name:SetAnchor(TOPRIGHT, r.ctl, TOPRIGHT, -6 / LABEL_SCALE, 1 / LABEL_SCALE)
        r.value:SetAnchor(BOTTOMRIGHT, r.ctl, BOTTOMRIGHT, -6 / VALUE_SCALE, 3 / VALUE_SCALE)
    else
        r.name:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        r.value:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        r.name:SetAnchor(TOPLEFT, r.ctl, TOPLEFT, 8 / LABEL_SCALE, 1 / LABEL_SCALE)
        r.value:SetAnchor(BOTTOMLEFT, r.ctl, BOTTOMLEFT, 8 / VALUE_SCALE, 3 / VALUE_SCALE)
    end
end

local function CreateRow(i)
    local n = "CombatStatMonitorLogRow" .. i
    local r = {}
    r.ctl = WM:CreateControl(n, ui.holder, CT_CONTROL)
    r.ctl:SetDimensions(ROW_W, ROW_H)
    r.ctl:SetMouseEnabled(false)
    r.ctl:SetHidden(true)

    r.bg = WM:CreateControl(n .. "BG", r.ctl, CT_TEXTURE)
    r.bg:SetAnchorFill(r.ctl)

    r.accent = WM:CreateControl(n .. "Acc", r.ctl, CT_TEXTURE)
    r.accent:SetAnchor(TOPLEFT, r.ctl, TOPLEFT, 0, 0)
    r.accent:SetAnchor(BOTTOMLEFT, r.ctl, BOTTOMLEFT, 0, 0)
    r.accent:SetWidth(3)

    -- 文字は既存フォントを縮小して使う(フォント名の有無に左右されない)
    r.name = WM:CreateControl(n .. "Name", r.ctl, CT_LABEL)
    r.name:SetFont(FontOf(LABEL_FACE, LABEL_SIZE))
    r.name:SetScale(LABEL_SCALE)
    if _G.TEXT_WRAP_MODE_ELLIPSIS then r.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end
    r.name:SetMaxLineCount(1)
    FitText(r.name, LABEL_FACE, LABEL_SIZE, LName(ITEMS[i]), ROW_W - 14)

    r.value = WM:CreateControl(n .. "Value", r.ctl, CT_LABEL)
    r.value:SetFont(FontOf(VALUE_FACE, VALUE_SIZE))
    r.value:SetScale(VALUE_SCALE)
    r.value:SetColor(1, 1, 1, 1)
    r.value:SetText("--")

    r.right = nil
    AlignRow(r, false)

    r.visible = false
    return r
end

local function ApplyTheme()
    if not ui then return end
    local t = sv.logTheme or 1
    for i, r in ipairs(ui.rows) do
        local c = ITEMS[i].color
        if t == 1 then
            -- ROYAL CYBER: 黒 + 金文字 + 項目色のアクセント
            r.bg:SetColor(0.03, 0.03, 0.06, 0.82)
            r.accent:SetColor(c[1], c[2], c[3], 1)
            r.accent:SetHidden(false)
            r.name:SetColor(0.85, 0.78, 0.55, 1)
        elseif t == 2 then
            -- ミニマル: 背景なし、数字だけ
            r.bg:SetColor(0, 0, 0, 0)
            r.accent:SetHidden(true)
            r.name:SetColor(0.8, 0.8, 0.8, 1)
        else
            -- ネオン: 項目色の文字とアクセント
            r.bg:SetColor(0, 0, 0, 0.7)
            r.accent:SetColor(c[1], c[2], c[3], 1)
            r.accent:SetHidden(false)
            r.name:SetColor(c[1], c[2], c[3], 1)
        end
    end
end

local function Previewing()
    return previewOn and sv.previewShow
end

local function ApplyAlpha()
    if not ui then return end
    local a = (sv.logOpacity or 100) / 100
    local show = sv.logEnabled and ui.count > 0
    if show and not Previewing() and logHidden then show = false end
    ui.holder:SetAlpha(show and a or 0)
end

local function UpdateRootVisibility()
    if not ui then return end
    if Previewing() then
        ui.root:SetHidden(false)
    elseif ui.fragment and ui.fragment:IsShowing() then
        ui.root:SetHidden(false)
    else
        ui.root:SetHidden(true)
    end
end

local function ApplyPosition()
    if not ui then return end
    ui.root:ClearAnchors()
    ui.root:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.logPosX, sv.logPosY)
end

local function Relayout()
    if not ui then return end
    local n = 0
    for i, item in ipairs(ITEMS) do
        local r = ui.rows[i]
        if sv[item.show] then
            n = n + 1
            local col, row
            if sv.logLayout == 2 then
                col, row = (n - 1) % 2, math.floor((n - 1) / 2)
            else
                col, row = 0, n - 1
            end
            r.ctl:ClearAnchors()
            r.ctl:SetAnchor(TOPLEFT, ui.holder, TOPLEFT, col * (ROW_W + GAP), row * (ROW_H + GAP))
            AlignRow(r, sv.logLayout == 2 and col == 1)
            r.ctl:SetHidden(false)
            r.visible = true
        else
            r.ctl:SetHidden(true)
            r.visible = false
        end
    end
    ui.count = n

    local cols, rows
    if n == 0 then
        cols, rows = 1, 1
    elseif sv.logLayout == 2 then
        cols = math.min(2, n)
        rows = math.ceil(n / cols)
    else
        cols, rows = 1, n
    end
    local w = cols * ROW_W + (cols - 1) * GAP
    local h = rows * ROW_H + (rows - 1) * GAP
    ui.holder:SetDimensions(w, h)
    ui.root:SetDimensions(w, h)
    ui.holder:SetScale((sv.logScale or 100) / 100)
    ApplyAlpha()
end

local function RowText(key)
    if key == "dps" then
        return FormatNumber(RecentPerSec(recent, S.stop or GetGameTimeMilliseconds()))
    elseif key == "dmgIn" then
        return FormatNumber(RecentPerSec(recentIn, S.stop or GetGameTimeMilliseconds()))
    elseif key == "kd" then
        local k, dd = KD.killsTotal, KD.deathsTotal
        if sv.logKdScope == 2 then k, dd = KD.killsMatch, KD.deathsMatch end
        local ratio = (dd > 0) and (k / dd) or k
        return k .. " / " .. dd .. "  (" .. string.format("%.1f", ratio) .. ")"
    end
    return "--"
end

function Refresh()
    if not ui or not sv.logEnabled then return end
    for i, item in ipairs(ITEMS) do
        local r = ui.rows[i]
        if r.visible then FitText(r.value, VALUE_FACE, VALUE_SIZE, RowText(item.key), ROW_W - 14) end
    end
end

---------------------------------------------------------------------------
-- 更新タイマー(戦闘中だけ0.3秒ごと)
---------------------------------------------------------------------------
local function Tick()
    if dirty or sv.logDps or sv.logDmgIn then
        dirty = false
        Refresh()
    end
end

local function StartTick()
    if tickRunning then return end
    tickRunning = true
    EM:RegisterForUpdate(TICK, 300, Tick)
end

local function StopTick()
    if not tickRunning then return end
    tickRunning = false
    EM:UnregisterForUpdate(TICK)
end

---------------------------------------------------------------------------
-- イベントの登録(必要な時だけ)
---------------------------------------------------------------------------
local function UpdateRegistration()
    local on = sv.logEnabled
    local rec = sv.sheetRecord
    local wantOut = rec or (on and sv.logDps)
    local wantKill = rec or (on and sv.logKd)
    local wantIn = rec or (on and sv.logDmgIn)
    local wantDead = rec or (on and sv.logKd)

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

local function CancelHold()
    holdToken = holdToken + 1
end

local function StartHold()
    CancelHold()
    local sec = sv.logHold or 10
    if sec <= 0 then
        logHidden = false
        ApplyAlpha()
        return
    end
    local token = holdToken
    zo_callLater(function()
        if token == holdToken and not combatNow then
            logHidden = true
            ApplyAlpha()
        end
    end, sec * 1000)
end

local function OnCombatState(_, inCombat)
    if not sv.logEnabled and not sv.sheetRecord then return end
    local now = GetGameTimeMilliseconds()
    if inCombat then
        if fightPending then SaveFight() end
        fightToken = fightToken + 1
        -- 戦闘前の回復などで開始時刻が早まらないようにする
        if S.stop or not S.start or now - S.start > 2000 then ResetStats() end
        combatNow = true
        S.start = S.start or now
        S.stop = nil
        CancelHold()
        logHidden = false
        ApplyAlpha()
        dirty = true
        Refresh()
        if sv.logEnabled then StartTick() end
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
        StopTick()
        dirty = false
        Refresh()
        StartHold()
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
    UpdateRootVisibility()
    ApplyAlpha()
    Refresh()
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
        sheet.banner:SetText("倒された " .. x.time .. (last and (": " .. Clean(last.src) .. " の " .. Clean(last.name)) or ""))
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

function SM.SheetMenuOptions()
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
    }
end

---------------------------------------------------------------------------
-- 外部(本体)から使う関数
---------------------------------------------------------------------------
function SM.LogSetPreview(on)
    previewOn = on
    UpdateRootVisibility()
    ApplyAlpha()
    if on then Refresh() end
end

function SM.LogApplyLang()
    if not ui then return end
    for i, r in ipairs(ui.rows) do FitText(r.name, LABEL_FACE, LABEL_SIZE, LName(ITEMS[i]), ROW_W - 14) end
end

function SM.LogRefreshPreview()
    UpdateRootVisibility()
    ApplyAlpha()
end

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
    dirty = false
    Refresh()
end

function SM.LogResetPosition()
    local w = GuiRoot:GetWidth() or 1920
    local h = GuiRoot:GetHeight() or 1080
    sv.logPosX = math.floor(w * 0.012)
    sv.logPosY = math.floor(h * 0.30)
end

function SM.LogDiag()
    local function ok(name) return _G[name] ~= nil and "OK" or "なし" end
    d("[戦闘ログ] 結果種別: DAMAGE=" .. ok("ACTION_RESULT_DAMAGE")
        .. " CRIT=" .. ok("ACTION_RESULT_CRITICAL_DAMAGE")
        .. " DOT=" .. ok("ACTION_RESULT_DOT_TICK")
        .. " DOT_CRIT=" .. ok("ACTION_RESULT_DOT_TICK_CRITICAL")
        .. " HEAL=" .. ok("ACTION_RESULT_HEAL"))
    d("[キル通知] API=" .. ok("EVENT_PVP_KILL_FEED_DEATH") .. " 登録=" .. tostring(reg.kill)
        .. " 受信=" .. feed.got .. " 自分のキル=" .. feed.mine)
    d("[戦闘ログ] 登録: 与=" .. tostring(reg.out) .. " 受=" .. tostring(reg.inn)
        .. " 死亡=" .. tostring(reg.dead) .. " / フィルタ: 与="
        .. tostring(_G.REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE ~= nil)
        .. " 受=" .. tostring(_G.REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE ~= nil))
    d("[戦闘ログ] 今の値: 与=" .. tostring(S.dmgOut) .. " 受=" .. tostring(S.dmgIn)
        .. " 回復=" .. tostring(S.healOut) .. "/" .. tostring(S.healIn)
        .. " キル=" .. tostring(KD.killsTotal) .. " デス=" .. tostring(KD.deathsTotal))
    d("[戦闘シート] 記録=" .. tostring(sv.sheetRecord) .. " 戦闘数=" .. #fights
        .. " デス記録=" .. tostring(lastDeath and lastDeath.total))
end

local function IndexOf(list, s)
    for i, v in ipairs(list) do
        if v == s then return i end
    end
    return 1
end

function SM.LogMenuOptions()
    local THEME_CHOICES = { "ROYAL CYBER (黒/金)", "ミニマル (数字だけ)", "ネオン (項目色の枠)" }
    local LAYOUT_CHOICES = { "縦一列", "2列" }
    local SCOPE_CHOICES = { "通算 (ログイン中)", "1試合ごと" }
    local maxX = math.floor(GuiRoot:GetWidth() or 1920)
    local maxY = math.floor(GuiRoot:GetHeight() or 1080)

    local function ItemCheck(label, key, tip)
        return {
            type = "checkbox", name = label, tooltip = tip,
            getFunc = function() return sv[key] end,
            setFunc = function(v)
                sv[key] = v
                UpdateRegistration()
                Relayout()
                Refresh()
            end,
        }
    end

    return {
        { type = "header", name = "戦闘ログ枠 (画面表示)" },
        {
            type = "checkbox", name = "戦闘ログを使う",
            getFunc = function() return sv.logEnabled end,
            setFunc = function(v)
                sv.logEnabled = v
                if v and (sv.logHold or 10) <= 0 then logHidden = false end
                UpdateRegistration()
                Relayout()
                Refresh()
            end,
        },
        ItemCheck("DPS(直近5秒)", "logDps"),
        ItemCheck("被ダメ(直近5秒)", "logDmgIn", "直近5秒に受けたダメージの1秒あたりの値"),
        ItemCheck("キル / デス (比) (PS5未確認)", "logKd", "敵プレイヤーへのとどめだけ数えます(NPC・アシストは除く)。"),
        {
            type = "dropdown", name = "キル/デスの集計範囲", choices = SCOPE_CHOICES,
            getFunc = function() return SCOPE_CHOICES[sv.logKdScope] or SCOPE_CHOICES[1] end,
            setFunc = function(s) sv.logKdScope = IndexOf(SCOPE_CHOICES, s); Refresh() end,
        },
        {
            type = "checkbox", name = "デスはPvPエリアのみ数える",
            getFunc = function() return sv.logKdPvpOnly end,
            setFunc = function(v) sv.logKdPvpOnly = v end,
        },
        {
            type = "slider", name = "戦闘後に残す秒数 (0=ずっと)", min = 0, max = 60, step = 1,
            getFunc = function() return sv.logHold end,
            setFunc = function(v)
                sv.logHold = v
                if v <= 0 then logHidden = false end
                ApplyAlpha()
            end,
        },
        {
            type = "dropdown", name = "ログのデザイン", choices = THEME_CHOICES,
            getFunc = function() return THEME_CHOICES[sv.logTheme] or THEME_CHOICES[1] end,
            setFunc = function(s) sv.logTheme = IndexOf(THEME_CHOICES, s); ApplyTheme() end,
        },
        {
            type = "dropdown", name = "ログの並び方", choices = LAYOUT_CHOICES,
            getFunc = function() return LAYOUT_CHOICES[sv.logLayout] or LAYOUT_CHOICES[1] end,
            setFunc = function(s) sv.logLayout = IndexOf(LAYOUT_CHOICES, s); Relayout() end,
        },
        {
            type = "slider", name = "ログの横位置 (X)", min = 0, max = maxX, step = 10,
            getFunc = function() return sv.logPosX end,
            setFunc = function(v) sv.logPosX = v; ApplyPosition() end,
        },
        {
            type = "slider", name = "ログの縦位置 (Y)", min = 0, max = maxY, step = 10,
            getFunc = function() return sv.logPosY end,
            setFunc = function(v) sv.logPosY = v; ApplyPosition() end,
        },
        {
            type = "slider", name = "ログの大きさ (%)", min = 50, max = 200, step = 5,
            getFunc = function() return sv.logScale end,
            setFunc = function(v) sv.logScale = v; Relayout() end,
        },
        {
            type = "slider", name = "ログの濃さ (%)", min = 20, max = 100, step = 5,
            getFunc = function() return sv.logOpacity end,
            setFunc = function(v) sv.logOpacity = v; ApplyAlpha() end,
        },
        {
            type = "button", name = "ログの位置を初期化",
            func = function()
                SM.LogResetPosition()
                ApplyPosition()
                d("[StatMonitor] ログの位置を初期化しました")
            end,
        },
        {
            type = "button", name = "記録をリセット (ログ・シート・キルデス)",
            func = function()
                SM.LogReset()
                d("[StatMonitor] 戦闘ログをリセットしました")
            end,
        },
    }
end

---------------------------------------------------------------------------
-- 初期化(本体から呼ばれる)
---------------------------------------------------------------------------
function SM.LogInit()
    SLASH_COMMANDS["/csm"] = SheetCommand
    sv = SM.sv
    if sv.logPosX == nil or sv.logPosY == nil then SM.LogResetPosition() end
    logHidden = (sv.logHold or 10) > 0

    ui = { rows = {}, count = 0 }
    ui.root = WM:CreateTopLevelWindow("CombatStatMonitorLogRoot")
    ui.root:SetMouseEnabled(false)
    ui.root:SetDrawLayer(DL_OVERLAY)
    ui.root:SetDrawTier(DT_HIGH)
    ui.root:SetHidden(true)

    ui.holder = WM:CreateControl("CombatStatMonitorLogHolder", ui.root, CT_CONTROL)
    ui.holder:SetAnchor(TOPLEFT, ui.root, TOPLEFT, 0, 0)
    ui.holder:SetMouseEnabled(false)

    for i = 1, #ITEMS do
        ui.rows[i] = CreateRow(i)
    end

    if ZO_SimpleSceneFragment then
        ui.fragment = ZO_SimpleSceneFragment:New(ui.root)
        if HUD_SCENE then HUD_SCENE:AddFragment(ui.fragment) end
        if HUD_UI_SCENE then HUD_UI_SCENE:AddFragment(ui.fragment) end
    else
        ui.root:SetHidden(false)
    end

    ApplyTheme()
    ApplyPosition()
    Relayout()

    EM:RegisterForEvent(NS .. "_State", EVENT_PLAYER_COMBAT_STATE, OnCombatState)
    EM:RegisterForEvent(NS .. "_Activated", EVENT_PLAYER_ACTIVATED, OnActivated)
    UpdateRegistration()
end
