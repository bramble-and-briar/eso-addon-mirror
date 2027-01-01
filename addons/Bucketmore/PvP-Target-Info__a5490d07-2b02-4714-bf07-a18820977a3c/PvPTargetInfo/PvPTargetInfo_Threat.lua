--[[
    PvPTargetInfo_Threat.lua  (v2.7.2)

    ⑤ 脅威警告(石化・腐食鎧)。UI①〜④とは独立した表示枠で、検知ロジックも別。
    既存のUI①②③④の処理には一切触れない。

    ■ 何を検知するか(v2.7.2: AbilityIdで照合し、技名一致は補助)
      ・石化   : Petrify / Fossilize / Shattering Rocks(自分に付いた時に警告)
      ・腐食鎧 : Corrosive Armor(次のどちらかで警告)
                  - 自分にオーラのダメージが入った時(使われてから約1秒後)
                  - 照準を合わせている敵プレイヤーが使用中になった時
      ・記録のみ: Core of Flame(警告せず、ログに名前とIDを残すだけ)

    ■ 検知の経路(PS5実機で届くかは未検証)
      A. 自分のバフ欄の走査(0.25秒ごと。UI④のProc CDと同じ方式で、実機で動作実績あり)
      B. EVENT_COMBAT_EVENT(自分が対象のイベントだけ。自分が発生源のものは除外)
      C. 照準の敵プレイヤーのバフ欄の走査(UI①と同じAPI)
      どの経路で検知したかは検知ログに残る。

    ■ v2.7.1の修正(PS5実機の報告: サンプル切替ボタンが反応しない・警告音の候補が出ない)
      ・サンプル表示は「設定画面を開いたか」の判定に頼らず、ボタンで直接ON/OFFできる専用の状態(sampleOn)にした。
        設定を開くと自動でONになり、閉じるとOFFに戻る。ボタンを押すとチャットに現在の状態を出す。
      ・警告音の選択肢は、設定画面を作る時点で確定させる(後から更新する方式はPS5で反映されなかったため)。

    ■ 限界(コメントに残す)
      ・「撃たれる前」の警告はできない。自分に効果・ダメージが入った時点の検知。
      ・石化は発動から効果までの猶予(掲示板情報で約1秒)が短いと、警告が間に合わない。
      ・IDは公開アドオン(LuiExtended)のデータで確認した値。PS5実機で同じIDが届くかは未検証。
        一致しない場合は検知ログの「対象外の被ダメージ」にIDと名前が残る。
]]

PvPTargetInfo = PvPTargetInfo or {}
local PTI = PvPTargetInfo
PTI.Threat = PTI.Threat or {}
local TH = PTI.Threat

local EVT = "PTI_Threat"
local POLL_MS = 250
local UI_MS = 100
local DEDUPE_SEC = 1.0
local CORROSIVE_SEC = 10
local LOG_CAP = 12
local NAME_CAP = 300
local LOG_THROTTLE = 3

-- 名前表(正規化=小文字。ここに無い名前は警告も記録もしない)
local DEFS = {
    petrify   = { label = "石化",   names = { "petrify", "fossilize", "shattering rocks" } },
    corrosive = { label = "腐食鎧", names = { "corrosive armor" } },
    coreflame = { label = "Core of Flame", names = { "core of flame" }, logOnly = true },
}
-- v2.7.2: 言語に左右されないAbilityId照合
local KEY_BY_ID = {
    [29037] = "petrify", [259090] = "petrify",   -- Petrify
    [32685] = "petrify", [54931]  = "petrify",   -- Fossilize
    [32678] = "petrify", [259138] = "petrify",   -- Shattering Rocks
    [17878] = "corrosive", [17879] = "corrosive",
}
-- 表示言語の技名を取得するID(スタン側のIDは汎用名の恐れがあるため使わない)
local NAME_IDS = { 29037, 32685, 32678, 17878 }
local OTHER_CAP = 8
local otherList, otherSeen = {}, {}
local damageResults = {}

local KEY_BY_NAME = {}
for key, def in pairs(DEFS) do
    for _, n in ipairs(def.names) do KEY_BY_NAME[n] = key end
end

-- 診断ログ用に拾うCC結果(存在する定数だけ使う)
local CC_NAMES = {
    "ACTION_RESULT_STUNNED", "ACTION_RESULT_FEARED", "ACTION_RESULT_DISORIENTED", "ACTION_RESULT_KNOCKBACK",
    "ACTION_RESULT_STAGGERED", "ACTION_RESULT_ROOTED", "ACTION_RESULT_CHARMED", "ACTION_RESULT_LEVITATED",
}
local ccResults = {}
local FADED_RESULT

-- 警告音の候補(存在する定数だけ選択肢に出す)
local SOUND_CANDIDATES = {
    "ABILITY_NOT_READY", "DUEL_BOUNDARY_WARNING", "GENERAL_ALERT_ERROR", "JUSTICE_NOW_KOS", "DUEL_START",
    "DUEL_WON", "DUEL_LOST", "ACHIEVEMENT_AWARDED", "CHAMPION_POINT_GAINED", "LEVEL_UP",
    "QUEST_COMPLETED", "MAP_PING", "GROUP_JOIN", "GROUP_LEAVE", "SKILL_LINE_ADDED",
}

local running = false
local nameCache, nameCacheN = {}, 0
local alerts = {}            -- key -> { startAt, untilAt, via, hit }
local lastFire = {}
local lastLog = {}
local logLines, logN = {}, 0
local presentPrev, presentNow = {}, {}
local win, labels
local sampleOn = false          -- サンプル表示(位置調整用)。設定を開くと自動ON・閉じるとOFF・ボタンで直接切替
local lastSettingsOpen = false
local uiTimerOn = false

local function Cfg() return PTI.sv and PTI.sv.threat or {} end
local function UICfg() return PTI.sv and PTI.sv.threatUI or {} end

local function NormName(text)
    if type(text) ~= "string" or text == "" then return "" end
    return zo_strlower(zo_strformat("<<t:1>>", text))
end

local function Classify(raw, abilityId)
    local byId = abilityId and KEY_BY_ID[abilityId]
    if byId then return byId end
    if type(raw) ~= "string" or raw == "" then return nil end
    local c = nameCache[raw]
    if c == nil then
        if nameCacheN >= NAME_CAP then nameCache, nameCacheN = {}, 0 end
        c = KEY_BY_NAME[NormName(raw)] or false
        nameCache[raw] = c
        nameCacheN = nameCacheN + 1
    end
    return c or nil
end

local function Stamp(now)
    if GetTimeString then return GetTimeString() end
    return string.format("%.0fs", now)
end

--------------------------------------------------------------------------
-- 診断ログ(セッション限り・保存しない。新しい順に表示)
--------------------------------------------------------------------------
local function Log(throttleKey, text, now)
    if throttleKey then
        local last = lastLog[throttleKey]
        if last and now - last < LOG_THROTTLE then return end
        lastLog[throttleKey] = now
    end
    logN = logN + 1
    logLines[(logN - 1) % LOG_CAP + 1] = { n = logN, text = string.format("[%s] %s", Stamp(now), text) }
end

local function FormatOther()
    if #otherList == 0 then return "" end
    return "\n--- 対象外の被ダメージ(IDごとに初回のみ) ---\n" .. table.concat(otherList, "\n")
end

function TH.FormatLog()
    if logN == 0 then
        return "(石化・腐食鎧・CCの記録はまだありません)" .. FormatOther()
    end
    local items = {}
    for _, e in pairs(logLines) do items[#items + 1] = e end
    table.sort(items, function(a, b) return a.n > b.n end)
    local out = {}
    for _, e in ipairs(items) do out[#out + 1] = e.text end
    return table.concat(out, "\n") .. FormatOther()
end

function TH.ClearLog()
    ZO_ClearTable(logLines)
    ZO_ClearTable(lastLog)
    ZO_ClearTable(otherList)
    ZO_ClearTable(otherSeen)
    logN = 0
end

--------------------------------------------------------------------------
-- 表示(独立したウィンドウ。位置・大きさはsv.threatUI)
--------------------------------------------------------------------------
local COLORS = { petrify = { 1.0, 0.45, 0.2 }, corrosive = { 0.65, 1.0, 0.3 } }

local function FontString()
    local size = tonumber(UICfg().fontSize) or 28
    return string.format("$(BOLD_FONT)|%d|thick-outline", size)
end

local function CreateWindow()
    if win then return end
    local WM = WINDOW_MANAGER
    win = WM:CreateTopLevelWindow("PTI_Threat_Window")
    win:SetDimensions(420, 90)
    win:SetMouseEnabled(false)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    win:SetDrawTier(DT_HIGH) -- 設定画面(LAM)より手前に描画する
    labels = {}
    local prev
    for i, key in ipairs({ "petrify", "corrosive" }) do
        local lb = WM:CreateControl("PTI_Threat_Label_" .. key, win, CT_LABEL)
        lb:SetFont(FontString())
        if lb.SetStyleColor then lb:SetStyleColor(0, 0, 0, 0.5) end
        if prev then lb:SetAnchor(TOP, prev, BOTTOM, 0, 2) else lb:SetAnchor(TOP, win, TOP, 0, 0) end
        lb:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        local c = COLORS[key]
        lb:SetColor(c[1], c[2], c[3], 1)
        lb:SetHidden(true)
        labels[key] = lb
        prev = lb
    end
end

function TH.ApplyPosition()
    if not win then return end
    local sv = UICfg()
    if type(sv.point) ~= "number" then sv.point = CENTER end
    if type(sv.relPoint) ~= "number" then sv.relPoint = CENTER end
    win:ClearAnchors()
    win:SetAnchor(sv.point, GuiRoot, sv.relPoint, sv.x or 0, sv.y or -250)
    win:SetScale(sv.scale or 1.0)
end

function TH.ApplyFontSize()
    if not labels then return end
    local f = FontString()
    for _, lb in pairs(labels) do lb:SetFont(f) end
end

local function IsPreviewShown()
    return sampleOn or (PTI.sv ~= nil and PTI.sv.previewMode == true)
end

local function AlertText(key, a, now)
    if key == "petrify" then return "石化!" end
    local remain = a.untilAt - now
    if remain < 0 then remain = 0 end
    local head = a.hit and "腐食鎧 範囲内!" or "腐食鎧 使用中"
    return string.format("%s %.1f", head, remain)
end

local function Render(now)
    if not labels then return false end
    local preview = IsPreviewShown()
    local any = false
    for _, key in ipairs({ "petrify", "corrosive" }) do
        local lb = labels[key]
        local a = alerts[key]
        local text
        if a and now >= a.untilAt then alerts[key] = nil; a = nil end
        if a then
            text = AlertText(key, a, now)
        elseif preview then
            text = (key == "petrify") and "石化!(サンプル)" or "腐食鎧 範囲内! 10.0(サンプル)"
        end
        if text then
            lb:SetText(text)
            lb:SetHidden(false)
            any = true
        else
            lb:SetHidden(true)
        end
    end
    return any
end

local StopUiTimer
local function UiTick()
    local now = GetGameTimeSeconds()
    local any = Render(now)
    if not any then
        if win then win:SetHidden(true) end
        StopUiTimer()
    end
end

local function EnsureUiTimer()
    if uiTimerOn then return end
    uiTimerOn = true
    EVENT_MANAGER:RegisterForUpdate(EVT .. "UI", UI_MS, UiTick)
end

StopUiTimer = function()
    if not uiTimerOn then return end
    uiTimerOn = false
    EVENT_MANAGER:UnregisterForUpdate(EVT .. "UI")
end

local Sync

function TH.RefreshVisibility()
    local sv = PTI.sv
    if not (sv and win) then return end
    Sync()
    -- 設定画面の開閉が変わった時だけ、サンプル表示を連動させる(ボタンでの切替はこの後も有効)
    local so = (PTI.UI and PTI.UI.settingsOpen) and true or false
    if so ~= lastSettingsOpen then
        lastSettingsOpen = so
        sampleOn = so
    end
    local preview = IsPreviewShown()
    local active = next(alerts) ~= nil
    local scenehidden = PTI.UI and PTI.UI.hiddenByScene and not preview
    local show = sv.enabled and UICfg().enabled ~= false and not scenehidden and (active or preview)
    if show then
        Render(GetGameTimeSeconds())
        win:SetHidden(false)
        EnsureUiTimer()
    else
        win:SetHidden(true)
        StopUiTimer()
    end
end

-- 設定画面から: サンプル表示のON/OFF切替。設定を開いたかどうかの判定に頼らず、直接切り替える。
-- 押すたびにチャットへ現在の状態を出す(PS5では画面の変化だけでは押せたか分からないため)。
function TH.ToggleSample()
    sampleOn = not sampleOn
    TH.RefreshVisibility()
    d(string.format("|c55CCFF[PvPTargetInfo]|r 脅威警告のサンプル表示: %s%s",
        sampleOn and "ON" or "OFF",
        sampleOn and "(画面に見えない場合は、横位置(X)を右へ動かしてください)" or ""))
    return sampleOn
end

function TH.IsSampleShown() return sampleOn end

--------------------------------------------------------------------------
-- 警告音
--------------------------------------------------------------------------
function TH.GetSoundChoices()
    local labels_, values = {}, {}
    if SOUNDS then
        for i, name in ipairs(SOUND_CANDIDATES) do
            if SOUNDS[name] then
                labels_[#labels_ + 1] = string.format("警告音%d (%s)", i, name)
                values[#values + 1] = name
            end
        end
    end
    if #labels_ == 0 then labels_[1], values[1] = "(使える警告音がありません)", "" end
    return labels_, values
end

local function ResolveSoundName()
    local want = Cfg().soundName
    if type(want) == "string" and want ~= "" and SOUNDS and SOUNDS[want] then return want end
    local _, values = TH.GetSoundChoices()
    return values[1] ~= "" and values[1] or nil
end

function TH.PlayAlertSound()
    local name = ResolveSoundName()
    if name and PlaySound and SOUNDS[name] then PlaySound(SOUNDS[name]) end
    return name
end

-- 設定画面の「試し鳴らし」用。どの音を鳴らしたかをチャットに出す
function TH.TestSound()
    local name = TH.PlayAlertSound()
    d(string.format("|c55CCFF[PvPTargetInfo]|r 警告音を鳴らしました: %s", tostring(name or "(使える音がありません)")))
end

--------------------------------------------------------------------------
-- 検知 → 警告
--------------------------------------------------------------------------
local VIA_TEXT = { buff = "自分のバフ欄", hit = "自分に命中", target = "照準の敵" }

-- key: "petrify"|"corrosive"|"coreflame"。via: "buff"|"hit"|"target"。endTime: 効果の終了時刻(あれば)
local function Fire(key, via, aName, abilityId, endTime)
    local now = GetGameTimeSeconds()
    local def = DEFS[key]
    Log(key .. via, string.format("%s検知(%s): %s id=%s", def.label, VIA_TEXT[via] or via, tostring(aName), tostring(abilityId)), now)
    if def.logOnly then return end
    local cfg = Cfg()
    if cfg[key] == false then return end

    local a = alerts[key]
    if key == "corrosive" then
        if a and now < a.untilAt then
            -- 継続中は鳴らし直さない。ただし「範囲内(自分に命中)」が分かったら表示だけ切り替える
            if via == "hit" and not a.hit then a.hit = true; Render(now) end
            return
        end
        local untilAt = now + CORROSIVE_SEC
        if via == "target" and type(endTime) == "number" then
            local remain = endTime - now
            if remain > 0 and remain <= CORROSIVE_SEC + 5 then untilAt = endTime end
        end
        alerts[key] = { startAt = now, untilAt = untilAt, via = via, hit = (via == "hit") }
    else
        if a and now < a.untilAt then return end -- 表示中は鳴らし直さない
        if lastFire[key] and now - lastFire[key] < DEDUPE_SEC then return end
        local sec = tonumber(cfg.petrifySec) or 3
        alerts[key] = { startAt = now, untilAt = now + sec, via = via }
    end
    lastFire[key] = now
    if cfg.sound ~= false then TH.PlayAlertSound() end
    TH.RefreshVisibility()
end

-- 経路B: 戦闘イベント(自分が対象のものだけ届く)
local function OnCombatEvent(_, result, _, aName, _, _, _, sType, _, _, _, _, _, _, _, _, abilityId)
    if sType == COMBAT_UNIT_TYPE_PLAYER then return end -- 自分が発生源(自分のバフ等)は除外
    if FADED_RESULT and result == FADED_RESULT then return end
    local key = Classify(aName, abilityId)
    if key then
        Fire(key, "hit", aName, abilityId)
    elseif ccResults[result] then
        local now = GetGameTimeSeconds()
        Log("cc" .. tostring(abilityId), string.format("自分に入ったCC: %s id=%s result=%s", tostring(aName), tostring(abilityId), tostring(result)), now)
    elseif damageResults[result] and abilityId and not otherSeen[abilityId] then
        otherSeen[abilityId] = true
        table.insert(otherList, 1, string.format("%s id=%s", tostring(aName), tostring(abilityId)))
        if #otherList > OTHER_CAP then table.remove(otherList) end
    end
end

-- 経路A・C: バフ欄の走査
local function ScanUnit(unitTag, isSelf, now)
    local n = GetNumBuffs(unitTag) or 0
    for i = 1, n do
        local name, startTime, endTime, _, _, _, _, _, _, _, abilityId, _, castByPlayer = GetUnitBuffInfo(unitTag, i)
        local key = Classify(name, abilityId)
        if key then
            if isSelf then
                -- 自分のバフ欄では、自分が使った効果(自分の腐食鎧など)は対象外
                if castByPlayer ~= true and key ~= "corrosive" then
                    local stamp = (type(startTime) == "number") and startTime or now
                    local id = key .. tostring(abilityId)
                    presentNow[id] = stamp
                    if presentPrev[id] == nil or zo_abs(stamp - presentPrev[id]) > 0.05 then
                        Fire(key, "buff", name, abilityId, endTime)
                    end
                end
            elseif key == "corrosive" then
                local id = "t:corrosive"
                local stamp = (type(startTime) == "number") and startTime or now
                presentNow[id] = stamp
                if presentPrev[id] == nil or zo_abs(stamp - presentPrev[id]) > 0.05 then
                    Fire(key, "target", name, abilityId, endTime)
                end
            end
        end
    end
end

local function Poll()
    local now = GetGameTimeSeconds()
    ZO_ClearTable(presentNow)
    ScanUnit("player", true, now)
    if Cfg().corrosive ~= false and DoesUnitExist("reticleover") and IsUnitPlayer("reticleover") then
        local isEnemy = PTI.Target and PTI.Target.IsEnemyPlayerTarget and PTI.Target.IsEnemyPlayerTarget()
        if isEnemy then ScanUnit("reticleover", false, now) end
    end
    presentPrev, presentNow = presentNow, presentPrev
end

--------------------------------------------------------------------------
-- 開始・停止(パネルOFF/アドオンOFFの間は全て解除する)
--------------------------------------------------------------------------
local function Start()
    if running then return end
    running = true
    ZO_ClearTable(presentPrev)
    ZO_ClearTable(presentNow)
    EVENT_MANAGER:RegisterForUpdate(EVT .. "Poll", POLL_MS, Poll)
    EVENT_MANAGER:RegisterForEvent(EVT .. "Combat", EVENT_COMBAT_EVENT, OnCombatEvent)
    if REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE then
        EVENT_MANAGER:AddFilterForEvent(EVT .. "Combat", EVENT_COMBAT_EVENT,
            REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    end
end

local function Stop()
    if not running then return end
    running = false
    EVENT_MANAGER:UnregisterForUpdate(EVT .. "Poll")
    EVENT_MANAGER:UnregisterForEvent(EVT .. "Combat", EVENT_COMBAT_EVENT)
    ZO_ClearTable(alerts)
    ZO_ClearTable(presentPrev)
    ZO_ClearTable(presentNow)
end

Sync = function()
    local sv = PTI.sv
    local want = sv and sv.enabled and sv.threatUI and sv.threatUI.enabled ~= false
    if want then Start() else Stop() end
end

function TH.Sync()
    Sync()
    TH.RefreshVisibility()
end

function TH.IsRunning() return running end

--------------------------------------------------------------------------
-- 初期化・コマンド
--------------------------------------------------------------------------
function TH.Initialize()
    local sv = PTI.sv
    if not sv then return end
    if type(sv.threatUI) ~= "table" then sv.threatUI = { enabled = true } end
    if type(sv.threat) ~= "table" then sv.threat = {} end
    for _, nm in ipairs(CC_NAMES) do
        local v = _G[nm]
        if v ~= nil then ccResults[v] = true end
    end
    FADED_RESULT = _G["ACTION_RESULT_EFFECT_FADED"]
    for _, nm in ipairs({ "ACTION_RESULT_DAMAGE", "ACTION_RESULT_CRITICAL_DAMAGE", "ACTION_RESULT_DOT_TICK",
        "ACTION_RESULT_DOT_TICK_CRITICAL", "ACTION_RESULT_BLOCKED_DAMAGE", "ACTION_RESULT_DAMAGE_SHIELDED" }) do
        local v = _G[nm]
        if v ~= nil then damageResults[v] = true end
    end
    if GetAbilityName then
        for _, id in ipairs(NAME_IDS) do
            local n = NormName(GetAbilityName(id))
            if n ~= "" then KEY_BY_NAME[n] = KEY_BY_ID[id] end
        end
        ZO_ClearTable(nameCache)
        nameCacheN = 0
    end
    CreateWindow()
    TH.ApplyPosition()
    TH.ApplyFontSize()
    Sync()
    TH.RefreshVisibility()
end

-- /pti threat log | clear | test
function TH.HandleCommand(rest)
    local sub = tostring(rest or ""):match("^%s*(%S*)") or ""
    local TAG = "|c55CCFF[PvPTargetInfo]|r "
    if sub == "log" then
        d(TAG .. "脅威警告の検知ログ(新しい順):")
        d(TH.FormatLog())
    elseif sub == "clear" then
        TH.ClearLog()
        d(TAG .. "検知ログを消去しました。")
    elseif sub == "test" then
        local now = GetGameTimeSeconds()
        alerts.petrify = { startAt = now, untilAt = now + (tonumber(Cfg().petrifySec) or 3), via = "buff" }
        alerts.corrosive = { startAt = now, untilAt = now + 5, via = "hit", hit = true }
        TH.PlayAlertSound()
        TH.RefreshVisibility()
        d(TAG .. "テスト表示を出しました(警告音つき)。")
    else
        d(TAG .. "/pti threat log || clear || test  (検知ログ表示 || 消去 || テスト表示)")
    end
end
