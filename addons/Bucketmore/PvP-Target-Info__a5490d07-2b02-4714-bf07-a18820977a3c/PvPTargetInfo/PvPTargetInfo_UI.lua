--[[
    PvPTargetInfo_UI.lua

    v1.4.1で修正: パネルが「中身がある時だけ表示」になっていたため、監視リストが
    空の初期状態では何も表示されずユーザーがパネルの位置すら確認できない不具合が
    あった。この版からは、有効になっているパネルは中身の有無に関わらず常時表示し、
    空の時は「登録なし」等のヒントを出す方式に変更している(Target.lua/Procs.lua側)。

    また、設定画面の開閉をOnShow/OnHideイベントで自動検知してプレビュー表示に
    切り替える仕組みは、確実に発火する保証がなく機能していなかったため廃止した。
    代わりに sv.previewMode という単純なON/OFF設定(設定画面のチェックボックス)で
    ユーザーが明示的にプレビューを切り替える方式にしている。単純な設定値の
    ON/OFFなので、動作しない余地がない。

    3つの独立したトップレベルウィンドウを持つ。

        buff   … UI①: 敵の重要バフ
        debuff … UI②: 敵の重要デバフ
        proc   … UI③: 自分のセットProc表示

    3つは互いに完全に独立していて、位置・大きさ(文字サイズ)・表示ON/OFFを
    個別に設定できる。片方を動かしてももう片方には一切影響しない。

    v1.4.11では各行に色付きバッジ(先頭1文字)を試したが、「カッコ悪い」との
    ことでv1.4.12で撤去した。v1.4.12〜v1.4.15では代わりにヘッダー部分を
    役割ごとに色分けした背景バー(「デザイン版」設定)を試したが、暗い背景の
    上では色の変化に気付きにくく改善もできなかったため、v1.4.16で背景バーの
    仕組みごと廃止した。代わりに、タイトル文字そのものの色をBUFF=明るい緑/
    DEBUFF=明るい赤/Proc=水色に固定し、切り替え設定は持たない(常時この配色)。
    背景バーより実装がシンプルになり、視認性の問題も原理的に起こらない。
--]]

-- v2.6.0 変更点(UI①②のみ。UI③Condition・UI④Proc CDの見た目は変更していない):
--   ・残り時間による文字の拡大・「!!!」・太い縁取りへの切替を廃止し、文字サイズ・書式を固定した。
--   ・各行の背面に半透明の暗い帯(行ごとに1枚)を追加。緊急度は帯の色味(黄→橙→赤)と
--     秒数・残り時間バーの色で表す。効果名の文字色はBUFF=緑/DEBUFF=赤の役割色のまま。
--   ・タイトルを小さく薄くした。長い効果名は(強)(弱)の語尾を残して省略する(FitName。
--     Label:GetTextWidthが使える場合のみ。未検証)。
--   ・行の高さは、拡大の余裕が不要になったためUI①②に限り縮めた(帯の内側に文字とバーを収める)。

PvPTargetInfo = PvPTargetInfo or {}
local PTI = PvPTargetInfo
PTI.UI = PTI.UI or {}

local WM = WINDOW_MANAGER

-- ウィンドウキーとSavedVariables上のサブテーブル名の対応
local SV_KEY = {
    buff   = "buffUI",
    debuff = "debuffUI",
    proc   = "procUI",
    cd     = "cdUI",  -- v2.1.0: UI④ Self Proc CD
}

-- v1.4.3で修正: 「重要バフ」「重要デバフ」の表記を廃止し、シンプルに
-- "BUFF" / "DEBUFF" とだけ表示する方式に変更した。
-- v1.4.23で修正: UI③の表示名を「PROC」から「CONDITION」に変更した
-- (内部の変数名・関数名(PTI.Procs等)はそのまま。表示上の名称のみ変更)。
local WINDOW_TITLES = {
    buff   = "BUFF",
    debuff = "DEBUFF",
    proc   = "CONDITION",
    cd     = "PROC CD",
}

-- v1.4.16で追加: ヘッダー背景バー方式(「デザイン版」設定)を廃止した代わりに、
-- タイトル文字そのものの色を役割ごとに固定した。設定項目は持たず常時この配色。
local TITLE_COLORS = {
    buff   = { 0.55, 1.00, 0.55 }, -- 明るい緑(BUFF)
    debuff = { 1.00, 0.40, 0.40 }, -- 明るい赤(DEBUFF)
    proc   = { 0.45, 0.85, 1.00 }, -- 水色(Proc)
    cd     = { 0.949, 0.949, 0.949 }, -- 白(Proc CD。標準配色は白/黄/緑)
}

PTI.UI.windows = PTI.UI.windows or {}

local function SVFor(key)
    return PTI.sv[SV_KEY[key]]
end

function PTI.UI.GetFontSize(key)
    local sv = SVFor(key)
    return (sv and sv.fontSize) or 16
end

-- v2.1.0: UI④(cd)だけ、背景透明でも読めるよう文字に縁取りを付ける。
local function FontStyle(key)
    if key == "cd" then return "thick-outline" end
    return "soft-shadow-thin"
end

function PTI.UI.RowFont(key)
    return string.format("$(BOLD_FONT)|%d|%s", PTI.UI.GetFontSize(key), FontStyle(key))
end

function PTI.UI.TitleFont(key)
    -- v2.6.0: UI①②のタイトルは行の文字より小さくする(情報の主役は行)。UI③④は従来通り+4。
    local size = PTI.UI.GetFontSize(key) + 4
    if key == "buff" or key == "debuff" then size = zo_max(12, PTI.UI.GetFontSize(key) - 2) end
    return string.format("$(BOLD_FONT)|%d|%s", size, FontStyle(key))
end

-- 縁取りの色を薄い黒にする(SetStyleColorがPS5で使えるかは未検証。無ければ何もしない)
function PTI.UI.ApplyOutline(label)
    if label and label.SetStyleColor then label:SetStyleColor(0, 0, 0, 0.5) end
end

-- v1.4.9で追加: UI①・UI②の各行の下に残り時間バーを敷くための寸法。
local ROW_BAR_HEIGHT = 3
local ROW_BAR_GAP = 4
local ROW_WIDTH = 260 -- containerのSetDimensionsと合わせてある(バーの全幅の基準)

-- v2.6.0: UI①②の行(帯)の内側余白。帯の上下に1pxの隙間を空けて隣の行と区別する。
local ROW_PAD_X = 4
local ROW_PAD_Y = 2
local BAND_GAP = 1
local BAR_INSET_BOTTOM = 2
local BAR_WIDTH = ROW_WIDTH - ROW_PAD_X * 2

local function IsBandKey(key) return key == "buff" or key == "debuff" end

-- 行の文字の左右・上の余白(UI①②のみ帯の内側に収める。UI③④は従来通り0)
local function RowPad(key)
    if IsBandKey(key) then return ROW_PAD_X, ROW_PAD_Y end
    return 0, 0
end

function PTI.UI.RowHeight(key)
    -- v2.6.0: UI①②は残り時間による文字拡大を廃止したので、拡大用の余裕(+6px)は不要になった。
    -- UI③④は従来通り(+14)。
    local base = PTI.UI.GetFontSize(key) + 14
    if IsBandKey(key) then base = PTI.UI.GetFontSize(key) + 8 end
    if key == "cd" then
        -- v2.1.0: UI④は「表示間隔」設定(rowGap)を行の高さに加える
        local sv = PTI.sv and PTI.sv.cdUI
        base = base + ((sv and sv.rowGap) or 0)
    end
    if key == "buff" or key == "debuff" then
        base = base + ROW_BAR_GAP + ROW_BAR_HEIGHT
    end
    return base
end

--------------------------------------------------------------------------

-- 残り時間による強調ティア(UI①・UI②で共通利用)
--
-- 判定は「画面に表示している秒数(zo_ceilで丸めた整数)」を基準にする。
-- 生の小数値で判定すると、表示上の秒数と強調色が食い違うことがあるため。
-- 色・フォントは呼び出しのたびに毎回SetColor/SetFontし直し、アルファ値も
-- 必ず1.0で明示指定する(前回値との差分チェックによる更新省略はしない)。
--
-- v1.4.9で変更: 残り6秒以上(ベース表示)の色を、UI①/UI②で固定の役割色に
-- 分けた(BUFF=緑系, DEBUFF=赤系)。これにより「今どちらのパネルを見て
-- いるか」ではなく「バフかデバフか」が色そのもので即座に分かるようにした。
-- 残り5秒以下の緊急枠(黄→オレンジ→赤)は従来通りBUFF/DEBUFF共通の
-- エスカレーション色で、役割色より優先して上書きする。
--------------------------------------------------------------------------
local BASE_COLORS = {
    buff   = { 0.35, 0.85, 0.45, 1 }, -- 緑系(BUFF)
    debuff = { 0.95, 0.35, 0.35, 1 }, -- 赤系(DEBUFF)
}

-- v2.6.0: 文字の拡大(sizeDelta)・太い縁取り(outline)・「!!!」(prefix)は廃止した(全段階で0/false/空)。
-- color は秒数と残り時間バーの色。bandTint は行の背面の帯の色味(nilは通常の黒)。
-- 効果名の文字色は段階に関わらず役割色(BASE_COLORS)のまま(RenderEntries側で指定)。
local IMPORTANT_TIERS = {
    { maxSeconds = 1,         color = { 1, 0.15, 0.15, 1 }, sizeDelta = 0, outline = false, prefix = "", bandTint = { 0.70, 0.05, 0.05 } }, -- 残り1秒以下: 赤
    { maxSeconds = 3,         color = { 1, 0.45, 0.10, 1 }, sizeDelta = 0, outline = false, prefix = "", bandTint = { 0.65, 0.28, 0.00 } }, -- 残り2〜3秒: オレンジ
    { maxSeconds = 5,         color = { 1, 0.92, 0.25, 1 }, sizeDelta = 0, outline = false, prefix = "", bandTint = { 0.55, 0.45, 0.00 } }, -- 残り4〜5秒: 黄色(アンバー)
    { maxSeconds = math.huge, color = nil,                  sizeDelta = 0, outline = false, prefix = "", bandTint = nil },                   -- 残り6秒以上・不明(永続等): BASE_COLORS[key]を使う
}

-- displaySecondsがnil(残り時間不明・永続系)の場合は「6秒以上」と同じ扱いにする。
-- keyには"buff"または"debuff"を渡す(ベース色の役割分けに使う)。
function PTI.UI.GetImportantTier(key, displaySeconds)
    local s = displaySeconds or math.huge
    for _, tier in ipairs(IMPORTANT_TIERS) do
        if s <= tier.maxSeconds then
            if tier.color then return tier end
            local base = BASE_COLORS[key] or { 0.75, 0.75, 0.8, 1 }
            return { maxSeconds = tier.maxSeconds, color = base, sizeDelta = tier.sizeDelta, outline = tier.outline, prefix = tier.prefix, bandTint = tier.bandTint }
        end
    end
    return IMPORTANT_TIERS[#IMPORTANT_TIERS]
end

function PTI.UI.BuildTierFont(key, sizeDelta, outline)
    local size = PTI.UI.GetFontSize(key) + (sizeDelta or 0)
    return string.format("$(BOLD_FONT)|%d|%s", size, outline and "thick-outline" or "soft-shadow-thin")
end

--------------------------------------------------------------------------
-- ウィンドウ生成(UI①・UI②・UI③で共通のファクトリ)
--------------------------------------------------------------------------
function PTI.UI.CreateWindow(key)
    local win = WM:CreateTopLevelWindow("PTI_Window_" .. key)
    win:SetDimensions(260, 40)
    win:SetMouseEnabled(false) -- PS5はマウス操作不可(移動は/ptiコマンドか設定画面のスライダーで行う)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    -- アドオン設定画面(LAM2パネル)は描画順(DrawTier)が高いオーバーレイのため、
    -- SetHiddenされていなくても裏に隠れて見えなくなる。DT_HIGHで手前に描画する。
    win:SetDrawTier(DT_HIGH)

    -- v1.4.16で修正: 背景バー方式の「デザイン版」ヘッダーは廃止した。
    -- タイトル文字そのものを役割色(TITLE_COLORS)で固定表示するだけの、
    -- 背景テクスチャを持たないシンプルな構成にした。
    local titleLabel = WM:CreateControl("PTI_Title_" .. key, win, CT_LABEL)
    titleLabel:SetFont(PTI.UI.TitleFont(key))
    titleLabel:SetAnchor(TOPLEFT, win, TOPLEFT, 4, 0)
    local tc = TITLE_COLORS[key] or { 1, 1, 1 }
    -- v2.6.0: UI①②のタイトルは少し薄くする(UI③④は従来通り不透明)
    titleLabel:SetColor(tc[1], tc[2], tc[3], IsBandKey(key) and 0.75 or 1)
    titleLabel:SetText(WINDOW_TITLES[key])
    if key == "cd" then PTI.UI.ApplyOutline(titleLabel) end

    local container = WM:CreateControl("PTI_Rows_" .. key, win, CT_CONTROL)
    container:SetAnchor(TOPLEFT, titleLabel, BOTTOMLEFT, -4, 6)
    container:SetDimensions(260, 200)

    local entry = {
        window = win,
        titleLabel = titleLabel,
        container = container,
        rowPool = {},
        key = key,
    }
    PTI.UI.windows[key] = entry
    return entry
end

function PTI.UI.GetWindow(key)
    return PTI.UI.windows[key]
end

-- key の行プールから index 番目の行を取得(無ければ生成)する共通ヘルパー。
-- Target.lua / Procs.lua の両方から呼ばれる。
function PTI.UI.AcquireRow(key, index)
    local entry = PTI.UI.windows[key]
    local rowPool = entry.rowPool
    local row = rowPool[index]
    if not row then
        local rowHeight = PTI.UI.RowHeight(key)
        local padX, padY = RowPad(key)

        -- v2.6.0: UI①②だけ、行の背面に半透明の帯を敷く(ラベルより先に作って背面に置く)。
        local band = nil
        if IsBandKey(key) then
            band = WM:CreateControl("PTI_RowBand_" .. key .. index, entry.container, CT_TEXTURE)
            band:SetTexture("EsoUI/Art/Miscellaneous/blank.dds")
            band:SetColor(0, 0, 0, 0.45)
            band:SetAnchor(TOPLEFT, entry.container, TOPLEFT, 0, (index - 1) * rowHeight + BAND_GAP)
            band:SetDimensions(ROW_WIDTH, rowHeight - BAND_GAP * 2)
            if band.SetDrawLevel then band:SetDrawLevel(0) end
        end

        local nameLabel = WM:CreateControl("PTI_RowName_" .. key .. index, entry.container, CT_LABEL)
        nameLabel:SetFont(PTI.UI.RowFont(key))
        nameLabel:SetAnchor(TOPLEFT, entry.container, TOPLEFT, padX, (index - 1) * rowHeight + padY)
        if nameLabel.SetDrawLevel then nameLabel:SetDrawLevel(1) end

        local timeLabel = WM:CreateControl("PTI_RowTime_" .. key .. index, entry.container, CT_LABEL)
        timeLabel:SetFont(PTI.UI.RowFont(key))
        timeLabel:SetAnchor(TOPRIGHT, entry.container, TOPRIGHT, -padX, (index - 1) * rowHeight + padY)
        if timeLabel.SetDrawLevel then timeLabel:SetDrawLevel(1) end

        row = { nameLabel = nameLabel, timeLabel = timeLabel, band = band }

        -- v1.4.9で追加: UI①(buff)・UI②(debuff)だけ、行の下端に残り時間バーを敷く。
        -- UI③(proc)は残り時間の概念を扱わないため生成しない。
        -- v2.6.0: バーは帯の内側(左右に余白、下端から少し上)に収める。
        if IsBandKey(key) then
            local barY = index * rowHeight - ROW_BAR_HEIGHT - BAR_INSET_BOTTOM
            local barBG = WM:CreateControl("PTI_RowBarBG_" .. key .. index, entry.container, CT_TEXTURE)
            barBG:SetTexture("EsoUI/Art/Miscellaneous/blank.dds")
            barBG:SetColor(1, 1, 1, 0.12)
            barBG:SetHeight(ROW_BAR_HEIGHT)
            barBG:SetAnchor(TOPLEFT, entry.container, TOPLEFT, ROW_PAD_X, barY)
            barBG:SetWidth(BAR_WIDTH)
            if barBG.SetDrawLevel then barBG:SetDrawLevel(2) end

            local barFill = WM:CreateControl("PTI_RowBarFill_" .. key .. index, entry.container, CT_TEXTURE)
            barFill:SetTexture("EsoUI/Art/Miscellaneous/blank.dds")
            barFill:SetHeight(ROW_BAR_HEIGHT)
            barFill:SetAnchor(TOPLEFT, entry.container, TOPLEFT, ROW_PAD_X, barY)
            barFill:SetWidth(BAR_WIDTH)
            if barFill.SetDrawLevel then barFill:SetDrawLevel(3) end

            row.barBG = barBG
            row.barFill = barFill
        end

        rowPool[index] = row
    end
    row.nameLabel:SetHidden(false)
    row.timeLabel:SetHidden(false)
    if row.band then row.band:SetHidden(false) end
    if row.barBG then row.barBG:SetHidden(false) end
    if row.barFill then row.barFill:SetHidden(false) end
    return row
end

function PTI.UI.ReleaseUnusedRows(key, fromIndex)
    local entry = PTI.UI.windows[key]
    local rowPool = entry.rowPool
    for i = fromIndex, #rowPool do
        rowPool[i].nameLabel:SetHidden(true)
        rowPool[i].timeLabel:SetHidden(true)
        if rowPool[i].band then rowPool[i].band:SetHidden(true) end
        if rowPool[i].barBG then rowPool[i].barBG:SetHidden(true) end
        if rowPool[i].barFill then rowPool[i].barFill:SetHidden(true) end
    end
end

-- 行の下の残り時間バーを更新する。percentがnilの場合はバーごと隠す
-- (案内行など、残り時間の概念がないケース用)。
function PTI.UI.SetRowBar(row, percent, color)
    if not row.barFill or not row.barBG then return end
    if not percent then
        row.barBG:SetHidden(true)
        row.barFill:SetHidden(true)
        return
    end
    if percent < 0 then percent = 0 elseif percent > 1 then percent = 1 end
    row.barBG:SetHidden(false)
    row.barFill:SetHidden(false)
    row.barFill:SetWidth(zo_max(1, BAR_WIDTH * percent))
    row.barFill:SetColor(color[1], color[2], color[3], 1)
end

-- v2.6.0: 行の背面の帯の色を設定する(UI①②のみ。bandが無い行では何もしない)。
-- tint=nilなら通常の黒。緊急色味(tintあり)のときは、濃さ設定が低くても色が分かるよう
-- 不透明度の下限(URGENT_BAND_MIN_ALPHA)を設ける。色・不透明度は呼び出しのたびに毎回設定する。
local URGENT_BAND_MIN_ALPHA = 0.35
function PTI.UI.SetRowBand(row, tint, opacity)
    if not row.band then return end
    local a = opacity or 0.45
    if tint then
        row.band:SetColor(tint[1], tint[2], tint[3], zo_max(a, URGENT_BAND_MIN_ALPHA))
    else
        row.band:SetColor(0, 0, 0, a)
    end
end

-- v2.6.0: 行の背面の濃さ(0.2〜0.7)と残り時間バー表示の設定値を読む。未設定は既定値。
function PTI.UI.GetBandOpacity(key)
    local sv = SVFor(key)
    local v = sv and sv.bandOpacity
    if type(v) ~= "number" then return 0.45 end
    if v < 0.2 then return 0.2 elseif v > 0.7 then return 0.7 end
    return v
end

function PTI.UI.IsBarEnabled(key)
    local sv = SVFor(key)
    return not (sv and sv.showBar == false)
end

--------------------------------------------------------------------------
-- v2.6.0: 長い効果名の省略(FitName)
--
-- 名前の領域(行幅 - 左右の余白 - 秒数の幅 - 隙間)に収まらないとき、名前の中間を".."で
-- 省略する。日本語版の語尾「(強)」「(弱)」と、末尾に付く「 x2」「 (終了)」等(tail)は必ず残す。
-- 幅の測定にはLabel:GetTextWidthを使う。このAPIが無い/数値を返さない場合は省略せず、
-- 従来どおり全文を表示する(PS5実機での可否は未検証)。
-- 同じ入力(名前・文字サイズ・領域幅・秒数の幅)なら前回の結果を再利用し、毎回測り直さない。
--------------------------------------------------------------------------
local KEEP_SUFFIXES = { "(強)", "(弱)", "（強）", "（弱）" }
local NAME_TIME_GAP = 8

-- UTF-8文字の先頭バイト位置の配列を返す(Lua 5.1互換。継続バイト128〜191は先頭にしない)
local function Utf8Starts(str)
    local starts = {}
    for i = 1, #str do
        local b = string.byte(str, i)
        if b < 128 or b >= 192 then starts[#starts + 1] = i end
    end
    return starts
end

local function SplitKeepSuffix(name)
    for _, suf in ipairs(KEEP_SUFFIXES) do
        if #name > #suf and string.sub(name, -#suf) == suf then
            return string.sub(name, 1, #name - #suf), suf
        end
    end
    return name, ""
end

-- row.nameLabelに表示する名前を決めてSetTextする。tailは名前の後ろに必ず残す文字列(スタック数・残像表示)。
function PTI.UI.SetFittedName(row, key, name, tail)
    tail = tail or ""
    local full = name .. tail
    local label, timeLabel = row.nameLabel, row.timeLabel
    if not (label.GetTextWidth and timeLabel.GetTextWidth) then
        label:SetText(full)
        return
    end

    local timeW = timeLabel:GetTextWidth()
    if type(timeW) ~= "number" then label:SetText(full) return end
    local availW = ROW_WIDTH - ROW_PAD_X * 2 - timeW - NAME_TIME_GAP

    local fitKey = full .. "|" .. tostring(PTI.UI.GetFontSize(key)) .. "|" .. tostring(zo_floor and zo_floor(availW) or math.floor(availW))
    if row.fitKey == fitKey then
        label:SetText(row.fitText)
        return
    end

    label:SetText(full)
    local w = label:GetTextWidth()
    local out = full
    if type(w) == "number" and w > availW then
        local base, suffix = SplitKeepSuffix(name)
        local starts = Utf8Starts(base)
        local n = #starts
        local function build(keep)
            local cut = (keep >= n) and #base or (starts[keep + 1] - 1)
            return string.sub(base, 1, cut) .. ".." .. suffix .. tail
        end
        -- 収まる最大の文字数を二分探索(最小1文字は残す)
        local lo, hi, best = 1, n - 1, 1
        while lo <= hi do
            local mid = math.floor((lo + hi) / 2)
            label:SetText(build(mid))
            local mw = label:GetTextWidth()
            if type(mw) == "number" and mw <= availW then best = mid lo = mid + 1 else hi = mid - 1 end
        end
        out = build(best)
    end
    row.fitKey, row.fitText = fitKey, out
    label:SetText(out)
end

-- 文字サイズ変更時、既存の行の位置・フォントを新しいサイズに合わせて更新する
function PTI.UI.RefreshRowLayout(key)
    local entry = PTI.UI.windows[key]
    if not entry then return end
    local rowHeight = PTI.UI.RowHeight(key)
    local padX, padY = RowPad(key)
    entry.titleLabel:SetFont(PTI.UI.TitleFont(key))
    for i, row in ipairs(entry.rowPool) do
        row.nameLabel:SetFont(PTI.UI.RowFont(key))
        row.timeLabel:SetFont(PTI.UI.RowFont(key))
        row.fitKey = nil -- 文字サイズが変わったので省略結果の再利用を無効にする
        row.nameLabel:ClearAnchors()
        row.nameLabel:SetAnchor(TOPLEFT, entry.container, TOPLEFT, padX, (i - 1) * rowHeight + padY)
        row.timeLabel:ClearAnchors()
        row.timeLabel:SetAnchor(TOPRIGHT, entry.container, TOPRIGHT, -padX, (i - 1) * rowHeight + padY)

        if row.band then
            row.band:ClearAnchors()
            row.band:SetAnchor(TOPLEFT, entry.container, TOPLEFT, 0, (i - 1) * rowHeight + BAND_GAP)
            row.band:SetDimensions(ROW_WIDTH, rowHeight - BAND_GAP * 2)
        end
        if row.barBG and row.barFill then
            local barY = i * rowHeight - ROW_BAR_HEIGHT - BAR_INSET_BOTTOM
            row.barBG:ClearAnchors()
            row.barBG:SetAnchor(TOPLEFT, entry.container, TOPLEFT, ROW_PAD_X, barY)
            row.barFill:ClearAnchors()
            row.barFill:SetAnchor(TOPLEFT, entry.container, TOPLEFT, ROW_PAD_X, barY)
        end
    end
end

--------------------------------------------------------------------------
-- 位置・表示制御
--------------------------------------------------------------------------
function PTI.UI.ApplyPosition(key)
    local entry = PTI.UI.windows[key]
    local sv = SVFor(key)
    if not entry or not sv then return end

    -- 過去バージョンの不具合で point/relPoint に文字列が保存されてしまう
    -- ケースを自動修復する(SetAnchorは数値定数を要求するため)。
    if type(sv.point) ~= "number" then sv.point = CENTER end
    if type(sv.relPoint) ~= "number" then sv.relPoint = CENTER end

    entry.window:ClearAnchors()
    entry.window:SetAnchor(sv.point, GuiRoot, sv.relPoint, sv.x, sv.y)
    entry.window:SetScale(sv.scale or 1.0)
end

function PTI.UI.ApplyAllPositions()
    PTI.UI.ApplyPosition("buff")
    PTI.UI.ApplyPosition("debuff")
    PTI.UI.ApplyPosition("proc")
    PTI.UI.ApplyPosition("cd")
end

function PTI.UI.ApplyFontSize(key)
    PTI.UI.RefreshRowLayout(key)
    if key == "buff" or key == "debuff" then
        if PTI.Target and PTI.Target.RefreshFonts then PTI.Target.RefreshFonts(key) end
    elseif key == "proc" then
        if PTI.Procs and PTI.Procs.RefreshFonts then PTI.Procs.RefreshFonts() end
    end
end

-- key のウィンドウを、全体の有効設定・そのウィンドウ自身の有効設定・
-- 現在のシーン(メニュー/マップが開いているか)だけで表示/非表示にする。
-- 中身(登録済みバフの有無等)は一切条件にしない — 空の時はTarget.lua/
-- Procs.lua側がヒント行を表示するため、パネル自体は常に見える
-- (ユーザーが位置を見失わないようにするため)。
--
-- v1.4.9で修正: sv.previewMode(位置調整用のプレビュー表示)がONの間だけは、
-- メニュー/マップが開いていても隠さない例外にした。これにより「設定画面を
-- 開いたまま位置を微調整したい」という用途はプレビューONの時に限って
-- 引き続き可能にしつつ、通常プレイ中(プレビューOFF)はメニュー/マップを
-- 開いたら確実にパネルが隠れるようにしている。
--
-- STEP5で追加: UI①(buff)・UI②(debuff)のみ、戦闘状態(PTI.UI.hiddenByCombat)を
-- 表示条件に追加した。UI③(proc/Condition)には一切影響しない。previewMode中は
-- この新条件も無視して従来通り表示する(位置調整のため)。
--
-- STEP6で追加: UI③(proc/Condition)は戦闘状態と完全に無関係に、「実際に表示
-- する行があるか(=登録したConditionが発動している、またはプレビュー中)」
-- だけを条件にした(PTI.UI.procHasContent。Procs.lua側のRefreshProcUIが
-- 毎ティック更新する)。UI①②の表示状態には一切依存しないし、UI③の表示状態も
-- UI①②には一切影響しない。previewMode中はこの新条件も無視して従来通り表示する。
function PTI.UI.SetWindowVisible(key)
    local entry = PTI.UI.windows[key]
    local sv = SVFor(key)
    if not entry or not sv then return end

    -- v2.5.1: sv.previewModeに加え、設定画面を開いている間(PTI.UI.settingsOpen)も
    -- プレビュー扱い(PTI.IsPreview)にして、各パネルを隠す条件を無効にする。
    local preview = PTI.IsPreview()
    local hiddenByScene = PTI.UI.hiddenByScene and not preview

    local hiddenByCombat = false
    if key == "buff" or key == "debuff" then
        hiddenByCombat = PTI.UI.hiddenByCombat and not preview and sv.displayMode ~= "always"
    end

    -- v2.1.0: UI④(cd)は、パネルON(PTI.ProcCD.Sync)で監視を開始し、表示する行が
    -- ある時(PTI.UI.cdHasContent、ProcCD.lua側が更新)だけ表示する。戦闘状態や
    -- UI①②③の表示状態には一切依存しない。previewMode中は従来通り表示する。
    local hiddenByEmptyCd = false
    if key == "cd" then
        if PTI.ProcCD and PTI.ProcCD.Sync then PTI.ProcCD.Sync() end
        hiddenByEmptyCd = (not preview) and not PTI.UI.cdHasContent
    end

    -- v2.4.0: UI④の表示モード「戦闘終了後は非表示」(ProcCD.luaがフラグを更新する。計測は止めない)
    local hiddenByCdMode = (key == "cd") and PTI.UI.cdHiddenAfterCombat and not preview

    local hiddenByEmptyProc = false
    -- v2.5.1: UI③の表示モード「戦闘終了後は非表示」(PTI.UI.procHiddenAfterCombat。
    -- OnCombatStateChanged/ApplyProcModeが更新する。検知・スキャンは止めない)
    local hiddenByProcMode = false
    if key == "proc" then
        hiddenByEmptyProc = (not preview) and not PTI.UI.procHasContent
        hiddenByProcMode = PTI.UI.procHiddenAfterCombat and not preview
    end

    local shouldShow = PTI.sv.enabled and not hiddenByScene and not hiddenByCombat
        and not hiddenByEmptyProc and not hiddenByProcMode
        and not hiddenByEmptyCd and not hiddenByCdMode and sv.enabled ~= false
    entry.window:SetHidden(not shouldShow)
end

function PTI.UI.RefreshVisibility()
    for key in pairs(PTI.UI.windows) do
        PTI.UI.SetWindowVisible(key)
    end
    -- v2.7.0: ⑤ 脅威警告(独立した表示枠)の表示も合わせて更新する
    if PTI.Threat and PTI.Threat.RefreshVisibility then PTI.Threat.RefreshVisibility() end
end

-- STEP5で追加: EVENT_PLAYER_COMBAT_STATEのハンドラ。ESO本体が戦闘に入った/
-- 抜けた瞬間にだけ1回発火する標準イベントで、常時ポーリングは発生しない
-- (PS5/CS向けの軽量方針に合致)。UI①②の表示だけを切り替え、検知ロジック・
-- UI③には一切触れない。
-- v2.5.1: UI③(Condition)の表示モード。
--   "always"=常時表示 / "combat"=戦闘終了後は非表示(戦闘終了からhideDelay秒後に隠し、
--   次の戦闘開始で即再表示)。戦闘の出入りは同じEVENT_PLAYER_COMBAT_STATEで判定する
--   (常時ポーリングは追加しない)。猶予中に再戦闘したら隠さない(世代番号でタイマーを無効化)。
local procHideToken = 0

function PTI.UI.ApplyProcMode()
    procHideToken = procHideToken + 1
    local mode = PTI.sv and PTI.sv.procUI and PTI.sv.procUI.displayMode
    PTI.UI.procHiddenAfterCombat = (mode == "combat") and not IsUnitInCombat("player")
    PTI.UI.SetWindowVisible("proc")
end

-- v2.5.1: 設定画面の開閉で呼ぶ。開いている間はUI①〜④(パネル表示ONのもの)をサンプル表示する
-- 一時フラグ(保存しない)。sv.previewMode(手動プレビュー)の値は変更しない。
function PTI.UI.SetSettingsOpen(flag)
    flag = flag and true or false
    if (PTI.UI.settingsOpen and true or false) == flag then return end
    PTI.UI.settingsOpen = flag
    PTI.UI.RefreshVisibility()
end

-- v2.7.2: 設定画面でONにした「プレビュー表示」は、閉じたら自動でOFFにする
function PTI.UI.EndPreview()
    if PTI.sv and PTI.sv.previewMode then PTI.sv.previewMode = false end
    PTI.UI.previewFromSettings = false
end

function PTI.UI.OnCombatStateChanged(_, inCombat)
    if inCombat and PTI.UI.previewFromSettings then PTI.UI.EndPreview() end
    PTI.UI.hiddenByCombat = not inCombat

    procHideToken = procHideToken + 1
    if inCombat then
        PTI.UI.procHiddenAfterCombat = false
    elseif PTI.sv.procUI.displayMode == "combat" then
        local tk = procHideToken
        local delay = math.max(0, tonumber(PTI.sv.procUI.hideDelay) or 5) * 1000
        zo_callLater(function()
            if tk == procHideToken and not IsUnitInCombat("player")
                and PTI.sv.procUI.displayMode == "combat" then
                PTI.UI.procHiddenAfterCombat = true
                PTI.UI.SetWindowVisible("proc")
            end
        end, delay)
    end

    PTI.UI.RefreshVisibility()
end

function PTI.UI.Initialize()
    PTI.UI.CreateWindow("buff")
    PTI.UI.CreateWindow("debuff")
    PTI.UI.CreateWindow("proc")
    PTI.UI.CreateWindow("cd")

    PTI.UI.ApplyAllPositions()
    PTI.UI.RefreshRowLayout("buff")
    PTI.UI.RefreshRowLayout("debuff")
    PTI.UI.RefreshRowLayout("proc")
    PTI.UI.RefreshRowLayout("cd")

    -- STEP5で追加: リロードUI等で既に戦闘中の場合に備え、IsUnitInCombatで
    -- 初期値を正しく設定してからRefreshVisibility()する(以後はイベント駆動)。
    PTI.sv.previewMode = false -- v2.7.2: 前回の切り忘れを持ち越さない
    PTI.UI.hiddenByCombat = not IsUnitInCombat("player")

    -- v2.5.1: UI③の表示モード初期値(「戦闘終了後は非表示」で戦闘外なら最初は隠す)
    PTI.UI.procHiddenAfterCombat = (PTI.sv.procUI.displayMode == "combat") and not IsUnitInCombat("player")

    -- STEP6で追加: procHasContentはProcs.lua側の最初のTickが来るまではfalse
    -- (=非表示)としておく(「発動していない時は勝手に表示しない」仕様のため)。
    PTI.UI.procHasContent = false
    PTI.UI.cdHasContent = false -- v2.1.0: ProcCD.luaが最初に行を作るまでは非表示

    PTI.UI.RefreshVisibility()

    EVENT_MANAGER:RegisterForEvent(PTI.name .. "UICombat", EVENT_PLAYER_COMBAT_STATE, PTI.UI.OnCombatStateChanged)

    -- v1.4.9で修正: 以前は「ワールドマップを開いた時だけ」自動的に隠す
    -- 作りだったため、インベントリ・キャラクターシート・クラフト・
    -- ギルドストア等の一般的なメニューを開いてもパネルが残ったままに
    -- なる不具合があった。判定を「ワールドマップかどうか」ではなく
    -- 「現在表示中のシーンが通常プレイ画面(hud/hudui)かどうか」に一般化し、
    -- それ以外のシーン(マップ・メニュー・会話・クラフト台UI等、種類を
    -- 問わず)が表示されている間は全パネルを隠すようにした。
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", function(scene, oldState, newState)
        if newState ~= SCENE_SHOWING and newState ~= SCENE_SHOWN then return end
        local sceneName = scene and scene.GetName and scene:GetName()
        local isGameplayScene = (sceneName == "hud" or sceneName == "hudui")

        PTI.UI.hiddenByScene = not isGameplayScene
        -- v2.5.1: 通常プレイ画面に戻ったら、設定画面表示中フラグを必ず解除する
        -- (閉じるイベントが届かなかった場合でも、サンプル表示が残らないための保険)
        if isGameplayScene then
            if PTI.UI.previewFromSettings then PTI.UI.EndPreview() end
            PTI.UI.settingsOpen = false
        end
        PTI.UI.RefreshVisibility()
    end)
end
