-- CombatStatMonitor v1.3.0
-- 自分のステータス(ダメージ・防御・貫通・クリティカル等)を変化した時だけ更新して表示する軽量アドオン。
-- 常時ループ(OnUpdate)は使わない。色変化の演出中だけ短い更新タイマーを動かし、終わると自動で止める。

CombatStatMonitor = CombatStatMonitor or {}
local SM = CombatStatMonitor
SM.name = "CombatStatMonitor"
SM.version = "1.3.0"

local EM = EVENT_MANAGER
local WM = WINDOW_MANAGER

local CELL_W, CELL_H = 106, 54   -- 枠線なし
local FLASH_MS = 2000
local REBASE_MS = 10000   -- 戦闘外でこの時間変化が無ければ、その値を基準にする
local FLASH_TICK = "CombatStatMonitor_FlashTick"
local PANEL_TITLE = "CombatStatMonitor"

local DEFAULTS = {
    enabled = true,
    showDamage = true, modeDamage = 1,   -- mode: 1=自動(高い方) 2=物理 3=魔法
    showResist = true, modeResist = 1,
    showCrit = true,
    showPen = true, modePen = 1,
    showCritDmg = false,
    showCritRes = false,
    layout = 1,    -- 1=2列(格子) 2=横一列 3=縦一列
    timing = 1,    -- 1=常時 2=戦闘中のみ 3=戦闘外は薄く
    flash = true,
    colorMode = 1,   -- 1=基準との比較(上=緑/下=赤) 2=変化の時だけ2秒光らせる 3=色を変えない
    showMit = true,  -- 防御の軽減率(%)
    arrowStyle = 1,  -- 1=なし 2=▲▼ 3=↑↓ 4=+-
    scale = 100,
    opacity = 100,
    previewShow = true,
    lang = 1,      -- 1=日本語 2=English
}

-- 表示順(2列のときは 左上=ダメージ 右上=防御 左下=クリ率 右下=貫通)
local ITEMS = {
    { key = "damage",  show = "showDamage",  mode = "modeDamage", kind = "pair",
      names = { { "武器ダメージ", "Weapon Damage" }, { "魔法ダメージ", "Spell Damage" } },
      stats = { "STAT_POWER", "STAT_SPELL_POWER" } },
    { key = "resist",  show = "showResist",  mode = "modeResist", kind = "pair",
      names = { { "物理防御", "Phys. Resist." }, { "魔法防御", "Spell Resist." } },
      stats = { "STAT_PHYSICAL_RESIST", "STAT_SPELL_RESIST" } },
    { key = "crit",    show = "showCrit",    kind = "crit",    name = { "クリティカル率", "Critical Chance" } },
    { key = "pen",     show = "showPen",     mode = "modePen", kind = "pair",
      names = { { "物理貫通", "Physical Penetration" }, { "魔法貫通", "Spell Penetration" } },
      stats = { "STAT_PHYSICAL_PENETRATION", "STAT_SPELL_PENETRATION" } },
    { key = "critdmg", show = "showCritDmg", kind = "critdmg", name = { "クリダメ", "Critical Damage" } },
    { key = "critres", show = "showCritRes", kind = "single",  name = { "クリティカル耐性", "Critical Resistance" },
      stat = "STAT_CRITICAL_RESISTANCE" },
}

local sv
local ui
local inCombat = false
local previewOpen = false
local flashRunning = false
local refreshPending = false
local rebaseToken = 0
local ScheduleRebase
SM.ready = false
SM.sig = { lam = 0, get = 0, set = 0, btn = 0, scene = 0 }

-- 表示言語(1=日本語 2=English)
local function T(pair)
    if type(pair) ~= "table" then return pair end
    if sv and sv.lang == 2 then return pair[2] or pair[1] end
    return pair[1]
end
SM.T = T

---------------------------------------------------------------------------
-- 数値の取得
---------------------------------------------------------------------------
local function GetStat(constName)
    local stat = _G[constName]
    if stat == nil or type(GetPlayerStat) ~= "function" then return nil end
    local ok, v = pcall(GetPlayerStat, stat, _G.STAT_BONUS_OPTION_APPLY_BONUS, _G.STAT_SOFT_CAP_OPTION_APPLY_SOFT_CAP)
    if ok and type(v) == "number" then return v end
    ok, v = pcall(GetPlayerStat, stat)
    if ok and type(v) == "number" then return v end
    return nil
end

-- クリティカル率(%)。変換APIがあれば使い、無ければ 21912 = 100% の近似式
local function GetCritChance()
    local r1 = GetStat("STAT_CRITICAL_STRIKE")
    local r2 = GetStat("STAT_SPELL_CRITICAL")
    local rating
    if r1 and r2 then rating = math.max(r1, r2) else rating = r1 or r2 end
    if not rating then return nil end
    if type(GetCriticalStrikeChance) == "function" then
        local ok, v = pcall(GetCriticalStrikeChance, rating)
        if ok and type(v) == "number" then return v, rating, "API" end
    end
    return rating / 219.12, rating, "近似"
end

-- クリティカルダメージ: 詳細ステータスAPIの定数名を決め打ち候補から1度だけ探す(PS5未確認)
-- 注意: _G 全体の総当たりは、触れてはいけない内部関数に触れてUIエラーになるため使わない
local critDmg = { tried = false, enum = nil, name = nil, checked = {} }

local CRIT_DMG_CANDIDATES = {
    "ADVANCED_STAT_DISPLAY_TYPE_CRITICAL_DAMAGE",
}

local function ResolveCritDamage()
    critDmg.tried = true
    critDmg.checked = {}
    if type(GetAdvancedStatValue) ~= "function" then return end
    for _, name in ipairs(CRIT_DMG_CANDIDATES) do
        local v = rawget(_G, name)
        if type(v) == "number" then
            local ok, a = pcall(GetAdvancedStatValue, v)
            critDmg.checked[#critDmg.checked + 1] = name .. (ok and type(a) == "number" and "=OK" or "=失敗")
            if ok and type(a) == "number" then
                critDmg.enum = v
                critDmg.name = name
                return
            end
        end
    end
end

local function GetCritDamage()
    if not critDmg.tried then ResolveCritDamage() end
    if not critDmg.enum then return nil end
    -- 戻り値は (表示形式, 固定値, %の値)。%の値は3つ目
    local ok, _, _, percent = pcall(GetAdvancedStatValue, critDmg.enum)
    if not ok or type(percent) ~= "number" then return nil end
    return percent
end

local function FormatNumber(v)
    local n = math.floor(v + 0.5)
    if type(ZO_CommaDelimitNumber) == "function" then return ZO_CommaDelimitNumber(n) end
    return tostring(n)
end

local function FormatPercent(v)
    return string.format("%.1f%%", v)
end

-- 項目ごとの (値, ラベル, %表示か)
local function ComputeItem(item)
    if item.kind == "pair" then
        local mode = sv[item.mode] or 1
        local a, b = GetStat(item.stats[1]), GetStat(item.stats[2])
        local idx
        if mode == 2 then
            idx = 1
        elseif mode == 3 then
            idx = 2
        elseif a and b then
            idx = (b > a) and 2 or 1
        else
            idx = a and 1 or 2
        end
        local v = (idx == 1) and a or b
        return v, T(item.names[idx]), false
    elseif item.kind == "crit" then
        local v = GetCritChance()
        return v, T(item.name), true
    elseif item.kind == "critdmg" then
        return GetCritDamage(), T(item.name), true
    else
        return GetStat(item.stat), T(item.name), false
    end
end

-- フレンド用一覧表に出す能力値(開いた時点の値。バフ込み)
function SM.ProfileStats()
    local list = {}
    local function add(label, v, isPercent)
        list[#list + 1] = { label, v == nil and "--" or (isPercent and FormatPercent(v) or FormatNumber(v)) }
    end
    add("武器ダメージ", GetStat("STAT_POWER"))
    add("魔法ダメージ", GetStat("STAT_SPELL_POWER"))
    add("クリティカル率", (GetCritChance()), true)
    local cd = GetCritDamage()
    if cd then add("クリダメ", cd, true) end
    add("物理貫通", GetStat("STAT_PHYSICAL_PENETRATION"))
    add("魔法貫通", GetStat("STAT_SPELL_PENETRATION"))
    add("物理防御", GetStat("STAT_PHYSICAL_RESIST"))
    add("魔法防御", GetStat("STAT_SPELL_RESIST"))
    add("クリ耐性", GetStat("STAT_CRITICAL_RESISTANCE"))
    add("HP再生", GetStat("STAT_HEALTH_REGEN_COMBAT"))
    add("マジカ再生", GetStat("STAT_MAGICKA_REGEN_COMBAT"))
    add("スタミナ再生", GetStat("STAT_STAMINA_REGEN_COMBAT"))
    return list
end

---------------------------------------------------------------------------
-- 表示(コントロール)
---------------------------------------------------------------------------
local GAP = 2   -- 枠線は無し。枠どうしの小さな隙間だけ
local LABEL_SCALE, VALUE_SCALE, ARROW_SCALE = 1, 1, 1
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


-- 左の列は左揃え、右の列は右揃え(下の別アドオンUIと同じ文字位置)
local function AlignCell(c, right)
    if c.right == right then return end
    c.right = right
    c.name:ClearAnchors()
    c.value:ClearAnchors()
    if right then
        c.name:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        c.value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        c.name:SetAnchor(TOPRIGHT, c.ctl, TOPRIGHT, -6 / LABEL_SCALE, 1 / LABEL_SCALE)
        c.value:SetAnchor(BOTTOMRIGHT, c.ctl, BOTTOMRIGHT, -6 / VALUE_SCALE, 3 / VALUE_SCALE)
        if c.sub then
            c.sub:ClearAnchors()
            c.sub:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
            c.sub:SetAnchor(TOPLEFT, c.ctl, TOPLEFT, 6 / LABEL_SCALE, 1 / LABEL_SCALE)
        end
    else
        c.name:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        c.value:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        c.name:SetAnchor(TOPLEFT, c.ctl, TOPLEFT, 6 / LABEL_SCALE, 1 / LABEL_SCALE)
        c.value:SetAnchor(BOTTOMLEFT, c.ctl, BOTTOMLEFT, 6 / VALUE_SCALE, 3 / VALUE_SCALE)
        if c.sub then
            c.sub:ClearAnchors()
            c.sub:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
            c.sub:SetAnchor(TOPRIGHT, c.ctl, TOPRIGHT, -6 / LABEL_SCALE, 1 / LABEL_SCALE)
        end
    end
end

local function CreateCell(i)
    local n = "CombatStatMonitorCell" .. i
    local c = {}
    c.ctl = WM:CreateControl(n, ui.holder, CT_CONTROL)
    c.ctl:SetDimensions(CELL_W, CELL_H)
    c.ctl:SetMouseEnabled(false)
    c.ctl:SetHidden(true)

    c.bg = WM:CreateControl(n .. "BG", c.ctl, CT_TEXTURE)
    c.bg:SetAnchorFill(c.ctl)
    c.bg:SetColor(0, 0, 0, 0.6)

    -- 文字は既存フォントを縮小して使う(フォント名の有無に左右されない)
    c.name = WM:CreateControl(n .. "Name", c.ctl, CT_LABEL)
    c.name:SetFont(FontOf(LABEL_FACE, LABEL_SIZE))
    c.name:SetScale(LABEL_SCALE)
    c.name:SetColor(0.9, 0.9, 0.9, 1)
    if _G.TEXT_WRAP_MODE_ELLIPSIS then c.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end
    c.name:SetMaxLineCount(1)

    c.value = WM:CreateControl(n .. "Value", c.ctl, CT_LABEL)
    c.value:SetFont(FontOf(VALUE_FACE, VALUE_SIZE))
    c.value:SetScale(VALUE_SCALE)
    c.value:SetColor(1, 1, 1, 1)

    -- 数字の横の矢印(設定でON)
    c.arrow = WM:CreateControl(n .. "Arrow", c.ctl, CT_LABEL)
    c.arrow:SetFont(FontOf(LABEL_FACE, 15))
    c.arrow:SetScale(ARROW_SCALE)
    c.arrow:SetHidden(true)

    -- 防御の軽減率(%): 防御の枠だけで使う
    c.sub = WM:CreateControl(n .. "Sub", c.ctl, CT_LABEL)
    c.sub:SetFont(FontOf(LABEL_FACE, 14))
    c.sub:SetScale(LABEL_SCALE)
    c.sub:SetColor(0.55, 0.9, 1, 1)
    c.sub:SetHidden(true)

    c.base = {}
    c.baseKey = nil
    c.state = 0

    c.right = nil
    AlignCell(c, false)

    c.visible = false
    c.last = nil
    c.label = nil
    c.flashUntil = 0
    return c
end

local function Previewing()
    return previewOpen and sv.previewShow
end

local function ApplyAlpha()
    if not ui then return end
    local a = (sv.opacity or 100) / 100
    local show = sv.enabled and ui.count > 0
    if show and not Previewing() then
        if sv.timing == 2 and not inCombat then
            show = false
        elseif sv.timing == 3 and not inCombat then
            a = a * 0.35
        end
    end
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
    ui.root:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.posX, sv.posY)
end

local function CritDmgAvailable()
    if not critDmg.tried then ResolveCritDamage() end
    return critDmg.enum ~= nil
end

local function Relayout()
    if not ui then return end
    local n = 0
    for i, item in ipairs(ITEMS) do
        local c = ui.cells[i]
        local want = sv[item.show]
        -- クリティカルダメージが取得できない環境では、空の枠を出さない
        if want and item.kind == "critdmg" and not CritDmgAvailable() then want = false end
        if want then
            n = n + 1
            local col, row
            if sv.layout == 2 then
                col, row = n - 1, 0
            elseif sv.layout == 3 then
                col, row = 0, n - 1
            else
                col, row = (n - 1) % 2, math.floor((n - 1) / 2)
            end
            c.ctl:ClearAnchors()
            c.ctl:SetAnchor(TOPLEFT, ui.holder, TOPLEFT, col * (CELL_W + GAP), row * (CELL_H + GAP))
            AlignCell(c, sv.layout == 1 and col == 1)
            c.ctl:SetHidden(false)
            c.visible = true
        else
            c.ctl:SetHidden(true)
            c.visible = false
            c.last = nil
            c.label = nil
            c.state = 0
        end
    end
    ui.count = n

    local cols, rows
    if n == 0 then
        cols, rows = 1, 1
    elseif sv.layout == 2 then
        cols, rows = n, 1
    elseif sv.layout == 3 then
        cols, rows = 1, n
    else
        cols = math.min(2, n)
        rows = math.ceil(n / cols)
    end
    local w = cols * CELL_W + (cols - 1) * GAP
    local h = rows * CELL_H + (rows - 1) * GAP
    ui.holder:SetDimensions(w, h)
    ui.root:SetDimensions(w, h)
    ui.holder:SetScale((sv.scale or 100) / 100)
    ApplyAlpha()
end

---------------------------------------------------------------------------
-- 更新(変化した時だけ)
---------------------------------------------------------------------------
local function FlashTick()
    if not ui then return end
    local now = GetGameTimeMilliseconds()
    local any = false
    for i = 1, #ui.cells do
        local c = ui.cells[i]
        if c.flashUntil and c.flashUntil > 0 then
            if now >= c.flashUntil then
                c.flashUntil = 0
                c.value:SetColor(1, 1, 1, 1)
            else
                any = true
            end
        end
    end
    if not any then
        EM:UnregisterForUpdate(FLASH_TICK)
        flashRunning = false
    end
end

local function StartFlashTick()
    if flashRunning then return end
    flashRunning = true
    EM:RegisterForUpdate(FLASH_TICK, 100, FlashTick)
end

local ARROWS = { nil, { "▲", "▼" }, { "↑", "↓" }, { "+", "-" } }
local GREEN = { 0.35, 1, 0.4 }
local RED = { 1, 0.3, 0.3 }

local function CurrentBar()
    if type(GetActiveWeaponPairInfo) == "function" then
        local ok, pair = pcall(GetActiveWeaponPairInfo)
        if ok and type(pair) == "number" then return pair end
    end
    return 1
end

-- 基準値(表/裏バー別)と比べて 1=上 / -1=下 / 0=同じ
local function Judge(c, v, isPercent)
    local base = c.base[c.baseKey]
    if base == nil then
        c.base[c.baseKey] = v
        return 0
    end
    local eps = isPercent and 0.05 or 0.5
    if v > base + eps then return 1 end
    if v < base - eps then return -1 end
    return 0
end

local function ApplyState(c)
    local col = (c.state == 1) and GREEN or ((c.state == -1) and RED or nil)
    if col then
        c.value:SetColor(col[1], col[2], col[3], 1)
    else
        c.value:SetColor(1, 1, 1, 1)
    end
    local set = ARROWS[sv.arrowStyle or 1]
    if set and col then
        c.arrow:SetText(c.state == 1 and set[1] or set[2])
        c.arrow:SetColor(col[1], col[2], col[3], 1)
        c.arrow:SetHidden(false)
    else
        c.arrow:SetHidden(true)
    end
end

local function ResetStates()
    if not ui then return end
    for i = 1, #ITEMS do
        local c = ui.cells[i]
        c.state = 0
        c.flashUntil = 0
        ApplyState(c)
    end
end

-- 数字の右(右揃えの枠では左)に矢印を置く
local function PositionArrow(c)
    if c.arrow:IsHidden() then return end
    local w = (c.value:GetTextWidth() or 0) * VALUE_SCALE
    local off = (6 + w + 3) / ARROW_SCALE
    c.arrow:ClearAnchors()
    if c.right then
        c.arrow:SetAnchor(BOTTOMRIGHT, c.ctl, BOTTOMRIGHT, -off, -4 / ARROW_SCALE)
    else
        c.arrow:SetAnchor(BOTTOMLEFT, c.ctl, BOTTOMLEFT, off, -4 / ARROW_SCALE)
    end
end

local function Refresh()
    if not ui or not sv.enabled then return end
    local mode = sv.colorMode or 1
    local bar = CurrentBar()
    local changed = false
    for i, item in ipairs(ITEMS) do
        local c = ui.cells[i]
        if c.visible then
            local v, label, isPercent = ComputeItem(item)
            if c.label ~= label then
                c.label = label
                FitText(c.name, LABEL_FACE, LABEL_SIZE, label,
                    CELL_W - 12 - (item.key == "resist" and 30 or 0))
                c.last = nil
            end
            if v == nil then
                FitText(c.value, VALUE_FACE, VALUE_SIZE, "--", CELL_W - 12)
                c.last = nil
                if c.state ~= 0 then
                    c.state = 0
                    ApplyState(c)
                end
                c.sub:SetHidden(true)
            else
                c.baseKey = bar .. "|" .. label
                if mode == 1 then
                    local st = Judge(c, v, isPercent)
                    if st ~= c.state then
                        c.state = st
                        ApplyState(c)
                    end
                elseif mode == 2 and c.last and v ~= c.last then
                    if v > c.last then
                        c.value:SetColor(GREEN[1], GREEN[2], GREEN[3], 1)
                    else
                        c.value:SetColor(RED[1], RED[2], RED[3], 1)
                    end
                    c.flashUntil = GetGameTimeMilliseconds() + FLASH_MS
                    StartFlashTick()
                end
                if c.last ~= v then changed = true end
                c.last = v
                FitText(c.value, VALUE_FACE, VALUE_SIZE, isPercent and FormatPercent(v) or FormatNumber(v),
                    CELL_W - 12 - ((sv.arrowStyle or 1) > 1 and 14 or 0))
                if c.state ~= 0 then PositionArrow(c) end
                if item.key == "resist" then
                    if sv.showMit ~= false then
                        local pct = v / 660
                        if pct > 50 then pct = 50 end
                        if pct < 0 then pct = 0 end
                        c.sub:SetText(string.format("%.0f%%", pct))
                        c.sub:SetHidden(false)
                    else
                        c.sub:SetHidden(true)
                    end
                end
            end
        end
    end
    if changed and mode == 1 and not inCombat then ScheduleRebase() end
end

-- 戦闘外で一定時間変化が無ければ、その時の値を「基準」にする(緑/赤の判定の元)
ScheduleRebase = function()
    rebaseToken = rebaseToken + 1
    local token = rebaseToken
    zo_callLater(function()
        if token ~= rebaseToken or inCombat or not ui or not sv then return end
        if (sv.colorMode or 1) ~= 1 then return end
        for i = 1, #ITEMS do
            local c = ui.cells[i]
            if c.visible and c.last ~= nil and c.baseKey then
                c.base[c.baseKey] = c.last
            end
        end
        Refresh()
    end, REBASE_MS)
end

-- 短時間に連続するイベントは1回にまとめる
local function RequestRefresh()
    if refreshPending then return end
    refreshPending = true
    zo_callLater(function()
        refreshPending = false
        Refresh()
    end, 100)
end

---------------------------------------------------------------------------
-- 設定画面を開いている間の表示(実際のHUDと同じ位置)
---------------------------------------------------------------------------
local function SetPreview(on)
    previewOpen = on
    UpdateRootVisibility()
    ApplyAlpha()
    if on then Refresh() end
end

local function InHudScene()
    if HUD_SCENE and HUD_SCENE.IsShowing and HUD_SCENE:IsShowing() then return true end
    if HUD_UI_SCENE and HUD_UI_SCENE.IsShowing and HUD_UI_SCENE:IsShowing() then return true end
    return false
end

-- 設定画面が開いた合図(どれか1つでも来れば実HUDを出す)。HUDに戻ったら消す
function SM.PreviewSignal(kind)
    SM.sig[kind] = (SM.sig[kind] or 0) + 1
    if previewOpen then return end
    if kind == "get" and (not SM.ready or InHudScene()) then return end
    SetPreview(true)
end

local function HookSceneClose()
    local function hook(scene)
        if scene and scene.RegisterCallback then
            scene:RegisterCallback("StateChange", function(_, newState)
                if newState == SCENE_SHOWN and SM.SheetHideFromScene then SM.SheetHideFromScene() end
                if newState == SCENE_SHOWN and SM.ProfileHideFromScene then SM.ProfileHideFromScene() end
                if newState == SCENE_SHOWN and previewOpen then
                    SM.sig.scene = SM.sig.scene + 1
                    SetPreview(false)
                end
            end)
        end
    end
    hook(HUD_SCENE)
    hook(HUD_UI_SCENE)
end

local function PanelIsOurs(panel)
    if panel == nil then return false end
    if panel == SM.panel then return true end
    return panel.data ~= nil and panel.data.name == PANEL_TITLE
end

---------------------------------------------------------------------------
-- 取得確認(チャットに表示)
---------------------------------------------------------------------------
local function PrintDiag()
    local function yn(b) return b and "OK" or "なし" end
    d("[CombatStatMonitor] 取得確認 v" .. SM.version)
    d("API: GetPlayerStat=" .. yn(type(GetPlayerStat) == "function")
        .. " クリ率変換=" .. yn(type(GetCriticalStrikeChance) == "function")
        .. " 詳細ステータス=" .. yn(type(GetAdvancedStatValue) == "function")
        .. " 更新イベント=" .. (SM.statEvents and #SM.statEvents > 0 and table.concat(SM.statEvents, ",") or "なし"))
    local function pair(label, c1, c2)
        local a, b = GetStat(c1), GetStat(c2)
        d(label .. ": " .. tostring(a) .. " / " .. tostring(b)
            .. ((_G[c1] == nil or _G[c2] == nil) and " (定数なし有)" or ""))
    end
    pair("ダメージ(武器/魔法)", "STAT_POWER", "STAT_SPELL_POWER")
    pair("防御(物理/魔法)", "STAT_PHYSICAL_RESIST", "STAT_SPELL_RESIST")
    pair("貫通(物理/魔法)", "STAT_PHYSICAL_PENETRATION", "STAT_SPELL_PENETRATION")
    local pct, rating, src = GetCritChance()
    d("クリ率: レーティング=" .. tostring(rating) .. " -> " .. tostring(pct) .. "% (" .. tostring(src) .. ")  クリ耐性=" .. tostring(GetStat("STAT_CRITICAL_RESISTANCE")))
    if not critDmg.tried then ResolveCritDamage() end
    d("クリダメ候補: 定数あり=" .. (#critDmg.checked > 0 and table.concat(critDmg.checked, ",") or "なし"))
    if critDmg.enum then
        local ok, a, b, c = pcall(GetAdvancedStatValue, critDmg.enum)
        d("クリダメ: 定数=" .. tostring(critDmg.name) .. " 戻り値=" .. tostring(a) .. ", " .. tostring(b) .. ", " .. tostring(c) .. (ok and "" or " (エラー)"))
    else
        d("クリダメ: 取得できる定数が見つかりません(この項目の枠は表示しません)")
    end
    if SM.LogDiag then SM.LogDiag() end
    if ui then
        for i, item in ipairs(ITEMS) do
            local c = ui.cells[i]
            if c.visible then
                d("基準 " .. tostring(c.label) .. ": 今=" .. tostring(c.last)
                    .. " 基準=" .. tostring(c.baseKey and c.base[c.baseKey]) .. " 判定=" .. tostring(c.state))
            end
        end
    end
    d("HUD表示の合図: LAMイベント=" .. SM.sig.lam .. " 値の読み取り=" .. SM.sig.get
        .. " 値の変更=" .. SM.sig.set .. " ボタン=" .. SM.sig.btn .. " HUD復帰=" .. SM.sig.scene
        .. " / 今のプレビュー=" .. (previewOpen and "ON" or "OFF"))
end

---------------------------------------------------------------------------
-- 設定画面(LibAddonMenu)
---------------------------------------------------------------------------
local function IndexOf(list, s)
    for i, v in ipairs(list) do
        if v == s then return i end
    end
    return 1
end

SM.IndexOf = IndexOf

local function BuildMenu()
    local LAM = _G.LibAddonMenu2
    if not LAM then return end

    local MODE_CHOICES = { "自動(高い方)", "物理(武器)", "魔法" }
    local LAYOUT_CHOICES = { "2列(格子)", "横一列", "縦一列" }
    local TIMING_CHOICES = { "常時表示", "戦闘中のみ表示", "戦闘外は薄く表示" }
    local COLOR_CHOICES = { "基準との比較 (上=緑 / 下=赤)", "変化の時だけ2秒光らせる", "色を変えない" }
    local ARROW_CHOICES = { "なし", "▲ ▼", "↑ ↓", "+ -" }

    local maxX = math.floor((GuiRoot:GetWidth() or 1920))
    local maxY = math.floor((GuiRoot:GetHeight() or 1080))

    local function ShowCheck(label, key, tip)
        return {
            type = "checkbox", name = label, tooltip = tip,
            getFunc = function() return sv[key] end,
            setFunc = function(v) sv[key] = v; Relayout(); Refresh() end,
        }
    end

    local function ModeDrop(label, key)
        return {
            type = "dropdown", name = label, choices = MODE_CHOICES,
            getFunc = function() return MODE_CHOICES[sv[key]] or MODE_CHOICES[1] end,
            setFunc = function(s) sv[key] = IndexOf(MODE_CHOICES, s); Refresh() end,
        }
    end

    local panelData = {
        type = "panel",
        name = PANEL_TITLE,
        displayName = "CombatStatMonitor - ステータス表示",
        author = "Bucketmore",
        version = SM.version,
        registerForRefresh = true,
    }

    local hudToggle = {
            type = "button", name = "設定中のHUD表示 切替",
            tooltip = "設定画面を開いている間だけ、実際のHUD表示を出す/隠す",
            func = function()
                SM.sig.btn = SM.sig.btn + 1
                if not previewOpen then
                    -- まだ出ていない時は、押すと必ず出す
                    sv.previewShow = true
                    SetPreview(true)
                else
                    sv.previewShow = not sv.previewShow
                end
                UpdateRootVisibility()
                ApplyAlpha()
                d("[CombatStatMonitor] 設定中のHUD表示: " .. (sv.previewShow and "ON" or "OFF"))
            end,
        }

    local options = {
        { type = "header", name = "ステータス枠: 表示する項目" },
        { type = "description", text = "設定画面を開いている間は、実際のHUDと同じ位置に表示されます。スライダーを動かすとその場で動きます。" },
        {
            type = "checkbox", name = "ステータス表示を使う",
            getFunc = function() return sv.enabled end,
            setFunc = function(v) sv.enabled = v; Relayout(); Refresh() end,
        },
        ShowCheck("ダメージ", "showDamage"),
        ModeDrop("ダメージの種類", "modeDamage"),
        ShowCheck("防御", "showResist"),
        ModeDrop("防御の種類", "modeResist"),
        ShowCheck("クリティカル率", "showCrit"),
        ShowCheck("貫通", "showPen"),
        ModeDrop("貫通の種類", "modePen"),
        ShowCheck("クリティカルダメージ (PS5未確認)", "showCritDmg", "取得できない場合は枠ごと表示されません。下の「取得確認」で確認できます。"),
        ShowCheck("クリティカル耐性", "showCritRes"),

        { type = "header", name = "ステータス枠: 見た目と位置" },
        {
            type = "dropdown", name = "並び方", choices = LAYOUT_CHOICES,
            getFunc = function() return LAYOUT_CHOICES[sv.layout] or LAYOUT_CHOICES[1] end,
            setFunc = function(s) sv.layout = IndexOf(LAYOUT_CHOICES, s); Relayout(); Refresh() end,
        },
        {
            type = "dropdown", name = "表示するタイミング", choices = TIMING_CHOICES,
            getFunc = function() return TIMING_CHOICES[sv.timing] or TIMING_CHOICES[1] end,
            setFunc = function(s) sv.timing = IndexOf(TIMING_CHOICES, s); ApplyAlpha() end,
        },
        {
            type = "dropdown", name = "バフ / デバフの色", choices = COLOR_CHOICES,
            tooltip = "基準は、戦闘外で10秒変化が無かった時の数字(表/裏バー別)です。基準より上=緑、下=赤",
            getFunc = function() return COLOR_CHOICES[sv.colorMode] or COLOR_CHOICES[1] end,
            setFunc = function(v)
                sv.colorMode = IndexOf(COLOR_CHOICES, v)
                ResetStates()
                Refresh()
            end,
        },
        {
            type = "dropdown", name = "数字の横の矢印", choices = ARROW_CHOICES,
            tooltip = "色と同じく、基準より上/下の時だけ数字の横に出ます。記号が表示されない時は別の記号にしてください",
            getFunc = function() return ARROW_CHOICES[sv.arrowStyle] or ARROW_CHOICES[1] end,
            setFunc = function(v)
                sv.arrowStyle = IndexOf(ARROW_CHOICES, v)
                for i = 1, #ITEMS do ApplyState(ui.cells[i]) end
                Refresh()
            end,
        },
        {
            type = "checkbox", name = "防御の軽減率 (%) を表示",
            tooltip = "防御 ÷ 660 (上限50%)。ゲーム内の値と合うかはPS5未確認",
            getFunc = function() return sv.showMit ~= false end,
            setFunc = function(v)
                sv.showMit = v
                for i, item in ipairs(ITEMS) do
                    if item.key == "resist" then ui.cells[i].sub:SetHidden(not v) end
                end
                Refresh()
            end,
        },
        {
            type = "slider", name = "横位置 (X)", min = 0, max = maxX, step = 10,
            getFunc = function() return sv.posX end,
            setFunc = function(v) sv.posX = v; ApplyPosition() end,
        },
        {
            type = "slider", name = "縦位置 (Y)", min = 0, max = maxY, step = 10,
            getFunc = function() return sv.posY end,
            setFunc = function(v) sv.posY = v; ApplyPosition() end,
        },
        {
            type = "slider", name = "大きさ (%)", min = 50, max = 200, step = 5,
            getFunc = function() return sv.scale end,
            setFunc = function(v) sv.scale = v; Relayout() end,
        },
        {
            type = "slider", name = "濃さ (%)", min = 20, max = 100, step = 5,
            getFunc = function() return sv.opacity end,
            setFunc = function(v) sv.opacity = v; ApplyAlpha() end,
        },
        {
            type = "button", name = "位置を初期化",
            func = function()
                SM.ResetPosition()
                ApplyPosition()
                d("[CombatStatMonitor] 位置を初期化しました")
            end,
        },

        { type = "header", name = "確認用" },
        {
            type = "button", name = "取得確認 (チャットに表示)",
            tooltip = "数値が正しく取れているかをチャットに出します",
            func = PrintDiag,
        },
    }

    -- 並び: 戦闘シート → HUD表示切替 → ステータス枠 → 確認用
    local top = SM.SheetMenuOptions and SM.SheetMenuOptions() or {}
    top[#top + 1] = { type = "header", name = "位置調整" }
    top[#top + 1] = hudToggle
    for i, o in ipairs(top) do table.insert(options, i, o) end
    if SM.ProfileMenuOptions then
        for i, o in ipairs(SM.ProfileMenuOptions()) do table.insert(options, i, o) end
    end

    -- 設定項目の「値を読む/変える」操作も、設定画面が開いている合図にする
    for _, o in ipairs(options) do
        if o.getFunc then
            local g = o.getFunc
            o.getFunc = function(...)
                SM.PreviewSignal("get")
                return g(...)
            end
        end
        if o.setFunc then
            local f = o.setFunc
            o.setFunc = function(...)
                SM.PreviewSignal("set")
                return f(...)
            end
        end
    end

    SM.panel = LAM:RegisterAddonPanel("CombatStatMonitorPanel", panelData)
    LAM:RegisterOptionControls("CombatStatMonitorPanel", options)

    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(panel)
        if PanelIsOurs(panel) then
            SM.sig.lam = SM.sig.lam + 1
            SetPreview(true)
            -- 設定画面側のシーン切替で隠された場合に備えて、少し後にもう一度出す
            zo_callLater(function()
                if previewOpen then
                    UpdateRootVisibility()
                end
            end, 300)
        end
    end)
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelClosed", function(panel)
        if PanelIsOurs(panel) then
            SetPreview(false)
            if SM.SheetHideFromScene then SM.SheetHideFromScene() end
            if SM.ProfileHideFromScene then SM.ProfileHideFromScene() end
        end
    end)
end

---------------------------------------------------------------------------
-- 初期化
---------------------------------------------------------------------------
function SM.ResetPosition()
    local w = GuiRoot:GetWidth() or 1920
    local h = GuiRoot:GetHeight() or 1080
    sv.posX = math.floor(w * 0.236)
    sv.posY = math.floor(h * 0.873)
end

local function BuildUI()
    ui = { cells = {}, count = 0 }
    ui.root = WM:CreateTopLevelWindow("CombatStatMonitorRoot")
    ui.root:SetMouseEnabled(false)
    ui.root:SetDrawLayer(DL_OVERLAY)
    ui.root:SetDrawTier(DT_HIGH)
    ui.root:SetHidden(true)

    ui.holder = WM:CreateControl("CombatStatMonitorHolder", ui.root, CT_CONTROL)
    ui.holder:SetAnchor(TOPLEFT, ui.root, TOPLEFT, 0, 0)
    ui.holder:SetMouseEnabled(false)

    for i = 1, #ITEMS do
        ui.cells[i] = CreateCell(i)
    end

    if ZO_SimpleSceneFragment then
        ui.fragment = ZO_SimpleSceneFragment:New(ui.root)
        if HUD_SCENE then HUD_SCENE:AddFragment(ui.fragment) end
        if HUD_UI_SCENE then HUD_UI_SCENE:AddFragment(ui.fragment) end
    else
        ui.root:SetHidden(false)
    end

    ApplyPosition()
    Relayout()
end

local function OnPlayerActivated()
    SM.ready = true
    Relayout()
    if type(IsUnitInCombat) == "function" then
        inCombat = IsUnitInCombat("player") and true or false
    end
    UpdateRootVisibility()
    ApplyAlpha()
    if not inCombat then ScheduleRebase() end
    RequestRefresh()
end

local function OnCombatState(_, inCombatNow)
    inCombat = inCombatNow and true or false
    ApplyAlpha()
    if not inCombat then ScheduleRebase() end
    RequestRefresh()
end

local function OnStatsChanged(_, unitTag)
    if type(unitTag) == "string" and unitTag ~= "player" then return end
    RequestRefresh()
end

local function OnEffectChanged()
    RequestRefresh()
end

local function RegisterEvents()
    EM:RegisterForEvent(SM.name .. "_Activated", EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EM:RegisterForEvent(SM.name .. "_Combat", EVENT_PLAYER_COMBAT_STATE, OnCombatState)

    SM.statEvents = {}
    for _, evName in ipairs({ "EVENT_STATS_UPDATED", "EVENT_STAT_UPDATE" }) do
        local ev = _G[evName]
        if ev then
            EM:RegisterForEvent(SM.name .. "_" .. evName, ev, OnStatsChanged)
            SM.statEvents[#SM.statEvents + 1] = evName
        end
    end

    -- バフ/デバフの増減で数値が動くため、自分のエフェクト変化でも更新(まとめて1回)
    local ns = SM.name .. "_Effect"
    EM:RegisterForEvent(ns, EVENT_EFFECT_CHANGED, OnEffectChanged)
    EM:AddFilterForEvent(ns, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= SM.name then return end
    EM:UnregisterForEvent(SM.name .. "_Loaded", EVENT_ADD_ON_LOADED)

    if SM.LogDefaults then
        for k, v in pairs(SM.LogDefaults) do DEFAULTS[k] = v end
    end
    sv = ZO_SavedVars:NewAccountWide("CombatStatMonitor_SV", 1, nil, DEFAULTS)
    SM.sv = sv
    sv.lang = 1   -- v1.2.5から日本語のみ
    if sv.posX == nil or sv.posY == nil then SM.ResetPosition() end

    BuildUI()
    if SM.LogInit then SM.LogInit() end
    BuildMenu()
    HookSceneClose()
    RegisterEvents()
end

EM:RegisterForEvent(SM.name .. "_Loaded", EVENT_ADD_ON_LOADED, OnAddOnLoaded)
