-- CombatStatMonitor v1.0.0
-- 自分のステータス(ダメージ・防御・貫通・クリティカル等)を変化した時だけ更新して表示する軽量アドオン。
-- 常時ループ(OnUpdate)は使わない。色変化の演出中だけ短い更新タイマーを動かし、終わると自動で止める。

CombatStatMonitor = CombatStatMonitor or {}
local SM = CombatStatMonitor
SM.name = "CombatStatMonitor"
SM.version = "1.0.0"

local EM = EVENT_MANAGER
local WM = WINDOW_MANAGER

local CELL_W, CELL_H, GAP = 224, 62, 4
local FLASH_MS = 2000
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
    scale = 100,
    opacity = 100,
    previewShow = true,
}

-- 表示順(2列のときは 左上=ダメージ 右上=防御 左下=クリ率 右下=貫通)
local ITEMS = {
    { key = "damage",  show = "showDamage",  mode = "modeDamage", kind = "pair",
      names = { "武器ダメージ", "魔法ダメージ" },
      stats = { "STAT_POWER", "STAT_SPELL_POWER" } },
    { key = "resist",  show = "showResist",  mode = "modeResist", kind = "pair",
      names = { "物理防御", "魔法防御" },
      stats = { "STAT_PHYSICAL_RESIST", "STAT_SPELL_RESIST" } },
    { key = "crit",    show = "showCrit",    kind = "crit",    name = "クリティカル率" },
    { key = "pen",     show = "showPen",     mode = "modePen", kind = "pair",
      names = { "物理貫通", "魔法貫通" },
      stats = { "STAT_PHYSICAL_PENETRATION", "STAT_SPELL_PENETRATION" } },
    { key = "critdmg", show = "showCritDmg", kind = "critdmg", name = "クリティカルダメージ" },
    { key = "critres", show = "showCritRes", kind = "single",  name = "クリティカル耐性",
      stat = "STAT_CRITICAL_RESISTANCE" },
}

local sv
local ui
local inCombat = false
local previewOpen = false
local flashRunning = false
local refreshPending = false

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

-- クリティカルダメージ: 詳細ステータスAPIの定数名を初回に1度だけ探す(PS5未確認)
local critDmg = { tried = false, enum = nil, name = nil }

local function ResolveCritDamage()
    critDmg.tried = true
    if type(GetAdvancedStatValue) ~= "function" then return end
    local candidates = {}
    for k, v in pairs(_G) do
        if type(k) == "string" and type(v) == "number"
            and (k:find("^ADVANCED_STAT") or k:find("^STAT_"))
            and k:find("CRIT") and k:find("DAMAGE") then
            candidates[#candidates + 1] = { k, v }
        end
    end
    table.sort(candidates, function(a, b) return a[1] < b[1] end)
    for _, c in ipairs(candidates) do
        local ok, a = pcall(GetAdvancedStatValue, c[2])
        if ok and type(a) == "number" then
            critDmg.enum = c[2]
            critDmg.name = c[1]
            return
        end
    end
end

local function GetCritDamage()
    if not critDmg.tried then ResolveCritDamage() end
    if not critDmg.enum then return nil end
    local ok, a, b = pcall(GetAdvancedStatValue, critDmg.enum)
    if not ok or type(a) ~= "number" then return nil end
    if type(b) == "number" and b > 0 and a == 0 then return b end
    return a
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
        return v, item.names[idx], false
    elseif item.kind == "crit" then
        local v = GetCritChance()
        return v, item.name, true
    elseif item.kind == "critdmg" then
        return GetCritDamage(), item.name, true
    else
        return GetStat(item.stat), item.name, false
    end
end

---------------------------------------------------------------------------
-- 表示(コントロール)
---------------------------------------------------------------------------
local function MakeLine(name, parent, w, h, a1, a2)
    local t = WM:CreateControl(name, parent, CT_TEXTURE)
    t:SetColor(1, 1, 1, 0.9)
    t:SetAnchor(a1, parent, a1, 0, 0)
    t:SetAnchor(a2, parent, a2, 0, 0)
    if w then t:SetWidth(w) end
    if h then t:SetHeight(h) end
    return t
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
    c.bg:SetColor(0, 0, 0, 0.55)

    MakeLine(n .. "T", c.ctl, nil, 2, TOPLEFT, TOPRIGHT)
    MakeLine(n .. "B", c.ctl, nil, 2, BOTTOMLEFT, BOTTOMRIGHT)
    MakeLine(n .. "L", c.ctl, 2, nil, TOPLEFT, BOTTOMLEFT)
    MakeLine(n .. "R", c.ctl, 2, nil, TOPRIGHT, BOTTOMRIGHT)

    c.name = WM:CreateControl(n .. "Name", c.ctl, CT_LABEL)
    c.name:SetFont("ZoFontGamepad18")
    c.name:SetColor(0.85, 0.85, 0.85, 1)
    c.name:SetAnchor(TOPLEFT, c.ctl, TOPLEFT, 8, 4)

    c.value = WM:CreateControl(n .. "Value", c.ctl, CT_LABEL)
    c.value:SetFont("ZoFontGamepad34")
    c.value:SetColor(1, 1, 1, 1)
    c.value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    c.value:SetAnchor(BOTTOMRIGHT, c.ctl, BOTTOMRIGHT, -8, -2)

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

local function Relayout()
    if not ui then return end
    local n = 0
    for i, item in ipairs(ITEMS) do
        local c = ui.cells[i]
        if sv[item.show] then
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
            c.ctl:SetHidden(false)
            c.visible = true
        else
            c.ctl:SetHidden(true)
            c.visible = false
            c.last = nil
            c.label = nil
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

local function Refresh()
    if not ui or not sv.enabled then return end
    for i, item in ipairs(ITEMS) do
        local c = ui.cells[i]
        if c.visible then
            local v, label, isPercent = ComputeItem(item)
            if c.label ~= label then
                c.label = label
                c.name:SetText(label)
                c.last = nil
            end
            if v == nil then
                c.value:SetText("--")
                c.last = nil
            else
                if sv.flash and c.last and v ~= c.last then
                    if v > c.last then
                        c.value:SetColor(0.35, 1, 0.4, 1)
                    else
                        c.value:SetColor(1, 0.3, 0.3, 1)
                    end
                    c.flashUntil = GetGameTimeMilliseconds() + FLASH_MS
                    StartFlashTick()
                end
                c.last = v
                c.value:SetText(isPercent and FormatPercent(v) or FormatNumber(v))
            end
        end
    end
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
    if critDmg.enum then
        local ok, a, b = pcall(GetAdvancedStatValue, critDmg.enum)
        d("クリダメ: 定数=" .. tostring(critDmg.name) .. " 戻り値=" .. tostring(a) .. ", " .. tostring(b) .. (ok and "" or " (エラー)"))
    else
        d("クリダメ: 取得できる定数が見つかりません(この項目は -- 表示になります)")
    end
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

local function BuildMenu()
    local LAM = _G.LibAddonMenu2
    if not LAM then return end

    local MODE_CHOICES = { "自動(高い方)", "物理(武器)", "魔法" }
    local LAYOUT_CHOICES = { "2列(格子)", "横一列", "縦一列" }
    local TIMING_CHOICES = { "常時表示", "戦闘中のみ表示", "戦闘外は薄く表示" }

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

    local options = {
        { type = "header", name = "表示する項目" },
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
        ShowCheck("クリティカルダメージ (PS5未確認)", "showCritDmg", "取得できない場合は -- と表示されます。下の「取得確認」で確認できます。"),
        ShowCheck("クリティカル耐性", "showCritRes"),

        { type = "header", name = "見た目と位置" },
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
            type = "checkbox", name = "増減で色を変える (上昇=緑 / 下降=赤)",
            getFunc = function() return sv.flash end,
            setFunc = function(v) sv.flash = v end,
        },
        {
            type = "slider", name = "横位置 (X)", min = 0, max = maxX, step = 1,
            getFunc = function() return sv.posX end,
            setFunc = function(v) sv.posX = v; ApplyPosition() end,
        },
        {
            type = "slider", name = "縦位置 (Y)", min = 0, max = maxY, step = 1,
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
            type = "button", name = "設定中のHUD表示 切替",
            tooltip = "設定画面を開いている間だけ、実際のHUD表示を出す/隠す",
            func = function()
                sv.previewShow = not sv.previewShow
                UpdateRootVisibility()
                ApplyAlpha()
                d("[CombatStatMonitor] 設定中のHUD表示: " .. (sv.previewShow and "ON" or "OFF"))
            end,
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

    SM.panel = LAM:RegisterAddonPanel("CombatStatMonitorPanel", panelData)
    LAM:RegisterOptionControls("CombatStatMonitorPanel", options)

    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(panel)
        if PanelIsOurs(panel) then
            SetPreview(true)
            -- 設定画面側のシーン切替で隠された場合に備えて、少し後にもう一度出す
            zo_callLater(function() if previewOpen then UpdateRootVisibility() end end, 300)
        end
    end)
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelClosed", function(panel)
        if PanelIsOurs(panel) then SetPreview(false) end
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
    if type(IsUnitInCombat) == "function" then
        inCombat = IsUnitInCombat("player") and true or false
    end
    UpdateRootVisibility()
    ApplyAlpha()
    RequestRefresh()
end

local function OnCombatState(_, inCombatNow)
    inCombat = inCombatNow and true or false
    ApplyAlpha()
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

    sv = ZO_SavedVars:NewAccountWide("CombatStatMonitor_SV", 1, nil, DEFAULTS)
    SM.sv = sv
    if sv.posX == nil or sv.posY == nil then SM.ResetPosition() end

    BuildUI()
    BuildMenu()
    RegisterEvents()
end

EM:RegisterForEvent(SM.name .. "_Loaded", EVENT_ADD_ON_LOADED, OnAddOnLoaded)
