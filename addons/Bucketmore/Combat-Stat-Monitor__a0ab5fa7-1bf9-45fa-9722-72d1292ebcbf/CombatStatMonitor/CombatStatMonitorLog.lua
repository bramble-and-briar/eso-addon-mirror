-- CombatStatMonitorLog.lua (v1.2.3)
-- 戦闘ログ枠(別枠): 与ダメージ/DPS/被ダメージ/DoT/回復/実測クリティカル率/最大ヒット/キルデス
-- 初期OFF。ONの間も、必要な項目がある時だけ戦闘イベントを登録する。画面更新は0.3秒にまとめる。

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
    logDmgOut = true, logDps = true, logDmgIn = true, logDot = true,
    logHeal = true, logCrit = true, logMax = true, logKd = true,
    logTheme = 1,      -- 1=ROYAL CYBER 2=ミニマル 3=ネオン
    logLayout = 1,     -- 1=縦一列 2=2列
    logHold = 10,      -- 戦闘後に残す秒数(0=ずっと)
    logKdScope = 1,    -- 1=通算(ログイン中) 2=1試合ごと
    logKdPvpOnly = true,
    logScale = 100,
    logOpacity = 100,
}

local ITEMS = {
    { key = "dmgOut", show = "logDmgOut", name = { "与ダメージ", "Damage Dealt" },            color = { 0.20, 0.85, 1.00 } },
    { key = "dps",    show = "logDps",    name = { "DPS (平均 / 直近5秒)", "DPS (Avg / 5s)" }, color = { 0.20, 0.85, 1.00 } },
    { key = "dmgIn",  show = "logDmgIn",  name = { "被ダメージ", "Damage Taken" },            color = { 1.00, 0.30, 0.30 } },
    { key = "dot",    show = "logDot",    name = { "DoTダメージ", "DoT Damage" },             color = { 0.70, 0.45, 1.00 } },
    { key = "heal",   show = "logHeal",   name = { "回復 (出 / 受)", "Healing (Out / In)" },  color = { 0.40, 1.00, 0.50 } },
    { key = "crit",   show = "logCrit",   name = { "実測クリティカル率", "Measured Crit Rate" }, color = { 1.00, 0.70, 0.20 } },
    { key = "max",    show = "logMax",    name = { "最大ヒット", "Max Hit" },                 color = { 0.90, 0.90, 0.50 } },
    { key = "kd",     show = "logKd",     name = { "キル / デス (比)", "Kills / Deaths (Ratio)" }, color = { 1.00, 0.85, 0.30 } },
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
for i = 1, 6 do recent[i] = { sec = 0, amt = 0 } end
local KD = { killsTotal = 0, deathsTotal = 0, killsMatch = 0, deathsMatch = 0, lastKillTargetType = nil }
local KIND = {}
local reg = { out = false, inn = false, dead = false }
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
    for i = 1, 6 do
        recent[i].sec = 0
        recent[i].amt = 0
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
AddKind("ACTION_RESULT_KILLING_BLOW", "kill")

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

local function AddRecent(v)
    local sec = math.floor(GetGameTimeMilliseconds() / 1000)
    local slot = recent[(sec % 6) + 1]
    if slot.sec ~= sec then
        slot.sec = sec
        slot.amt = 0
    end
    slot.amt = slot.amt + v
end

local function RecentDps(nowMs)
    local sec = math.floor(nowMs / 1000)
    local sum = 0
    for i = 1, 6 do
        local r = recent[i]
        if r.sec > sec - 5 and r.sec <= sec then sum = sum + r.amt end
    end
    return sum / 5
end

-- eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType,
-- sourceName, sourceType, targetName, targetType, hitValue
local function OnCombatOut(_, result, _, _, _, _, _, sourceType, _, targetType, hitValue)
    if PLAYER and sourceType ~= PLAYER then return end
    local kind = KIND[result]
    if not kind then return end
    local selfTarget = PLAYER ~= nil and targetType == PLAYER
    if kind == "kill" then
        if not selfTarget and KdActive() then
            KD.killsTotal = KD.killsTotal + 1
            KD.killsMatch = KD.killsMatch + 1
            KD.lastKillTargetType = targetType
            dirty = true
        end
        return
    end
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
    if kind == "dot" or kind == "dotc" then S.dot = S.dot + hitValue end
    if hitValue > S.maxHit then S.maxHit = hitValue end
    AddRecent(hitValue)
    dirty = true
end

local function OnCombatIn(_, result, _, _, _, _, _, _, _, targetType, hitValue)
    if PLAYER and targetType ~= PLAYER then return end
    local kind = KIND[result]
    if not kind or kind == "kill" then return end
    if not hitValue or hitValue <= 0 then return end
    Touch()
    if kind == "heal" then
        S.healIn = S.healIn + hitValue
    else
        S.dmgIn = S.dmgIn + hitValue
    end
    dirty = true
end

local function OnDeath()
    if KdActive() then
        KD.deathsTotal = KD.deathsTotal + 1
        KD.deathsMatch = KD.deathsMatch + 1
        dirty = true
    end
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
    if key == "dmgOut" then
        return FormatNumber(S.dmgOut)
    elseif key == "dps" then
        local now = S.stop or GetGameTimeMilliseconds()
        local avg = 0
        if S.start then
            local el = (now - S.start) / 1000
            if el < 1 then el = 1 end
            avg = S.dmgOut / el
        end
        return FormatNumber(avg) .. " / " .. FormatNumber(RecentDps(now))
    elseif key == "dmgIn" then
        return FormatNumber(S.dmgIn)
    elseif key == "dot" then
        local pct = (S.dmgOut > 0) and (S.dot / S.dmgOut * 100) or 0
        return FormatNumber(S.dot) .. " (" .. string.format("%.0f%%", pct) .. ")"
    elseif key == "heal" then
        return FormatNumber(S.healOut) .. " / " .. FormatNumber(S.healIn)
    elseif key == "crit" then
        if S.hits > 0 then return string.format("%.1f%% (%d/%d)", S.crits / S.hits * 100, S.crits, S.hits) end
        return "--"
    elseif key == "max" then
        return FormatNumber(S.maxHit)
    elseif key == "kd" then
        local k, dd = KD.killsTotal, KD.deathsTotal
        if sv.logKdScope == 2 then k, dd = KD.killsMatch, KD.deathsMatch end
        local ratio = (dd > 0) and (k / dd) or k
        return k .. " / " .. dd .. "  (" .. string.format("%.1f", ratio) .. ")"
    end
    return "--"
end

local function Refresh()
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
    if dirty or sv.logDps then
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
    local wantOut = on and (sv.logDmgOut or sv.logDps or sv.logDot or sv.logHeal
        or sv.logCrit or sv.logMax or sv.logKd)
    local wantIn = on and (sv.logDmgIn or sv.logHeal)
    local wantDead = on and sv.logKd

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
    if not sv.logEnabled then return end
    local now = GetGameTimeMilliseconds()
    if inCombat then
        combatNow = true
        if S.stop or not S.start then ResetStats() end
        S.start = S.start or now
        S.stop = nil
        CancelHold()
        logHidden = false
        ApplyAlpha()
        dirty = true
        Refresh()
        StartTick()
    else
        combatNow = false
        S.stop = now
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
        .. " HEAL=" .. ok("ACTION_RESULT_HEAL")
        .. " KILL=" .. ok("ACTION_RESULT_KILLING_BLOW"))
    d("[戦闘ログ] 登録: 与=" .. tostring(reg.out) .. " 受=" .. tostring(reg.inn)
        .. " 死亡=" .. tostring(reg.dead) .. " / フィルタ: 与="
        .. tostring(_G.REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE ~= nil)
        .. " 受=" .. tostring(_G.REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE ~= nil))
    d("[戦闘ログ] 今の値: 与=" .. tostring(S.dmgOut) .. " 受=" .. tostring(S.dmgIn)
        .. " DoT=" .. tostring(S.dot) .. " 回復=" .. tostring(S.healOut) .. "/" .. tostring(S.healIn)
        .. " キル=" .. tostring(KD.killsTotal) .. " デス=" .. tostring(KD.deathsTotal)
        .. " 直近キルの相手種別=" .. tostring(KD.lastKillTargetType))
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
        { type = "header", name = "戦闘ログ (別枠)" },
        { type = "description", text = "ステータス枠とは別に表示します。初期はOFFで、OFFの間は戦闘イベントを使いません。" },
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
        ItemCheck("与ダメージ", "logDmgOut"),
        ItemCheck("DPS (平均 / 直近5秒)", "logDps"),
        ItemCheck("被ダメージ", "logDmgIn"),
        ItemCheck("DoTダメージ", "logDot"),
        ItemCheck("回復 (出 / 受)", "logHeal"),
        ItemCheck("実測クリティカル率", "logCrit"),
        ItemCheck("最大ヒット", "logMax"),
        ItemCheck("キル / デス (比) (PS5未確認)", "logKd", "キルは「とどめ」だけ数えます。取れない場合は0のままです。"),
        {
            type = "dropdown", name = "キル/デスの集計範囲", choices = SCOPE_CHOICES,
            getFunc = function() return SCOPE_CHOICES[sv.logKdScope] or SCOPE_CHOICES[1] end,
            setFunc = function(s) sv.logKdScope = IndexOf(SCOPE_CHOICES, s); Refresh() end,
        },
        {
            type = "checkbox", name = "キル/デスはPvPのみ数える",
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
            type = "button", name = "ログをリセット (数値とキルデス)",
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
