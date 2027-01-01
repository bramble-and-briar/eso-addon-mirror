--[[
    PvPTargetInfo_Settings.lua

    LibAddonMenu-2.0(LAM2)を使った設定パネル。

    修正版での変更点:
      - 「設定画面を開いたら自動でプレビュー表示に切り替える」仕組み(OnShow/OnHide
        イベントフック)は、確実に発火する保証がなく機能していなかったため廃止。
        代わりに「プレビュー表示」チェックボックス(sv.previewMode)を手動で
        ON/OFFする方式にした。単純な設定値のON/OFFなので動作しない余地がない。
      - オプション項目が大量に並んで分かりにくかったため、LAM2の「サブメニュー」
        機能でUI①・UI②・UI③ごとに折りたたみセクションへ再編。それぞれのセクションに
        「パネル設定」と「登録(表示するバフ/デバフ)」をまとめて置き、
        どの設定が何のためのものか一目で分かるようにした。
      - 重要バフ/デバフの個別ON/OFFを40個のチェックボックスで並べる方式は撤去し、
        1つの手動編集欄(id:名前:1/0)にまとめて、UIの見た目をすっきりさせた。
      - 修正改定3: 手動登録は必須ではなくなり、「自動検知」設定を追加。
        既定でON。状態異常(スタン等)とMajor/Minor系の効果は登録なしで
        自動的に重要バフ/デバフとして表示される。手動登録は、それでも
        拾えない効果を追加したい場合の任意機能という位置づけに変更した。

    ESOの「設定 → アドオン」メニューはゲームパッド操作に対応しているため、
    PS5でもコントローラーでこの画面から調整できる。
    (チャットコマンド /pti ... も引き続き使用可能)
--]]

PvPTargetInfo = PvPTargetInfo or {}
local PTI = PvPTargetInfo
PTI.Settings = PTI.Settings or {}

--------------------------------------------------------------------------
-- 監視リストのシリアライズ(手動編集欄用)
-- 形式: "id:名前:1" (1=表示ON, 0=表示OFF) をカンマ区切りで並べたもの
--------------------------------------------------------------------------
local function SerializeWatchList(kind)
    local list = PTI.Target.GetWatchListSorted(kind)
    local parts = {}
    for _, e in ipairs(list) do
        table.insert(parts, string.format("%d:%s:%s", e.id, e.name, e.enabled and "1" or "0"))
    end
    return table.concat(parts, ",")
end

local function DeserializeWatchList(kind, text)
    PTI.Target.ClearWatch(kind)
    for entry in string.gmatch(text or "", "[^,]+") do
        local idStr, name, enabledStr = entry:match("^%s*(%d+)%s*:%s*(.-)%s*:%s*([01])%s*$")
        local id = tonumber(idStr)
        if id and name and name ~= "" then
            PTI.Target.AddWatch(kind, id, name)
            PTI.Target.SetWatchEnabled(kind, id, enabledStr == "1")
        end
    end
end

--------------------------------------------------------------------------
-- 学習モードの候補ドロップダウンを最新の状態に更新する
--------------------------------------------------------------------------
function PTI.Settings.RefreshProcPendingDropdown()
    local dd = _G["PTI_ProcPendingDropdown"]
    if not dd or not dd.UpdateChoices then return end
    if not (PTI.Procs and PTI.Procs.GetPendingChoices) then return end
    local labels, values = PTI.Procs.GetPendingChoices()
    if #labels == 0 then labels, values = { "(候補なし。学習モードON後にセット効果を発動させてください)" }, { "" } end
    pcall(function() dd:UpdateChoices(labels, values) end)
end

--------------------------------------------------------------------------
-- v2.6.3: Proc CD設定(装備中セットの状態・セットごとの表示ON/OFF)を最新にする
--------------------------------------------------------------------------
PTI.Settings.cdForm = PTI.Settings.cdForm or { toggleKey = "" }

function PTI.Settings.RefreshCdUI()
    local CD = PTI.ProcCD
    if not CD then return end
    local form = PTI.Settings.cdForm
    local dd = _G["PTI_CD_ToggleDd"]
    if CD.GetToggleChoices then
        local labels, values = CD.GetToggleChoices()
        local found = false
        for _, v in ipairs(values) do if v == form.toggleKey then found = true break end end
        if not found then form.toggleKey = values[1] or "" end
        -- v2.7.1: PS5ではUpdateChoicesだけでは一覧が更新されないため、設定画面に渡した表そのものの
        -- 中身を入れ替える(同じ表を参照しているので、後から作られるコントロールにも反映される)
        local tl, tv = PTI.Settings.cdToggleLabels, PTI.Settings.cdToggleValues
        if tl and tv then
            for i = #tl, 1, -1 do tl[i] = nil end
            for i = #tv, 1, -1 do tv[i] = nil end
            for i, l in ipairs(labels) do tl[i] = l end
            for i, v in ipairs(values) do tv[i] = v end
        end
        if dd and dd.UpdateChoices then pcall(function() dd:UpdateChoices(labels, values) end) end
    end
    for _, ref in ipairs({ "PTI_CD_SetStatus", "PTI_CD_ToggleDd", "PTI_CD_ToggleCb" }) do
        local c = _G[ref]
        if c and c.UpdateValue then pcall(function() c:UpdateValue() end) end
    end
end

-- v2.7.0: ⑤ 脅威警告の設定表示(検知ログ・警告音の選択肢)を最新にする
function PTI.Settings.RefreshThreatUI()
    local TH = PTI.Threat
    if not TH then return end
    -- v2.7.1: 警告音の選択肢は設定画面を作る時点で確定させるため、ここでは検知ログだけ更新する
    local c = _G["PTI_TH_Log"]
    if c and c.UpdateValue then pcall(function() c:UpdateValue() end) end
end

function PTI.Settings.RefreshWatchPendingDropdowns()
    local buffDd = _G["PTI_BuffPendingDropdown"]
    if buffDd and buffDd.UpdateChoices and PTI.Target and PTI.Target.GetPendingChoices then
        local labels, values = PTI.Target.GetPendingChoices("buff")
        if #labels == 0 then labels, values = { "(候補なし。学習モードON後に敵のバフを表示させてください)" }, { "" } end
        pcall(function() buffDd:UpdateChoices(labels, values) end)
    end

    local debuffDd = _G["PTI_DebuffPendingDropdown"]
    if debuffDd and debuffDd.UpdateChoices and PTI.Target and PTI.Target.GetPendingChoices then
        local labels, values = PTI.Target.GetPendingChoices("debuff")
        if #labels == 0 then labels, values = { "(候補なし。学習モードON後に敵のデバフを表示させてください)" }, { "" } end
        pcall(function() debuffDd:UpdateChoices(labels, values) end)
    end
end

--------------------------------------------------------------------------
-- UI①/UI②/UI③共通の「パネル設定(表示・位置・大きさ)」を組み立てるヘルパー
--------------------------------------------------------------------------
local function BuildPanelControls(controls, key, svKey, defaultPos)
    table.insert(controls, {
        type = "checkbox",
        name = "このパネルを表示する",
        tooltip = "OFFにするとこのパネルだけ非表示にできます。",
        getFunc = function() return PTI.sv[svKey].enabled end,
        setFunc = function(value)
            PTI.sv[svKey].enabled = value
            -- v2.0.7: パネルOFF中は①②のスキャンを止めるため、ON/OFF直後に再評価して
            -- 即座に再開/停止する(ConditionはUI側の既存処理で整合する)。
            if (key == "buff" or key == "debuff") and PTI.Target and PTI.Target.ForceRefresh then
                PTI.Target.ForceRefresh()
            end
            -- v2.1.0: UI④をOFFにしたらProc CDの監視(Tick・イベント)も止める
            if key == "cd" and PTI.ProcCD and PTI.ProcCD.Sync then PTI.ProcCD.Sync() end
            PTI.UI.RefreshVisibility()
        end,
    })
    table.insert(controls, {
        type = "slider",
        name = "横位置 (X)",
        tooltip = "マイナスで画面左へ、プラスで画面右へ動きます。",
        min = -800, max = 800, step = 5,
        getFunc = function() return PTI.sv[svKey].x end,
        setFunc = function(value)
            PTI.sv[svKey].x = value
            PTI.UI.ApplyPosition(key)
        end,
        width = "full",
    })
    table.insert(controls, {
        type = "slider",
        name = "縦位置 (Y)",
        tooltip = "マイナスで画面上へ、プラスで画面下へ動きます。",
        min = -800, max = 800, step = 5,
        getFunc = function() return PTI.sv[svKey].y end,
        setFunc = function(value)
            PTI.sv[svKey].y = value
            PTI.UI.ApplyPosition(key)
        end,
        width = "full",
    })
    table.insert(controls, {
        type = "slider",
        name = "大きさ (%)",
        min = 50, max = 200, step = 5,
        getFunc = function() return zo_round(PTI.sv[svKey].scale * 100) end,
        setFunc = function(value)
            PTI.sv[svKey].scale = value / 100
            PTI.UI.ApplyPosition(key)
        end,
        width = "full",
    })
    table.insert(controls, {
        type = "slider",
        name = "文字サイズ",
        min = 10, max = 32, step = 1,
        getFunc = function() return PTI.sv[svKey].fontSize end,
        setFunc = function(value)
            PTI.sv[svKey].fontSize = value
            PTI.UI.ApplyFontSize(key)
        end,
        width = "full",
    })
    table.insert(controls, {
        type = "slider",
        name = "最大表示件数",
        tooltip = "このパネルに同時に並べる項目数の上限です。",
        min = 1, max = 10, step = 1,
        getFunc = function() return PTI.sv[svKey].maxRows end,
        setFunc = function(value) PTI.sv[svKey].maxRows = value end,
        width = "full",
    })
    -- v2.6.0: UI①②(buff/debuff)だけの見た目設定。値は各パネルのsvに独立して保存する。
    -- 設定画面を開いている間の実HUDサンプル表示(v2.5.1)に、0.1秒周期の描画で即座に反映される。
    if key == "buff" or key == "debuff" then
        table.insert(controls, {
            type = "slider",
            name = "背景の濃さ (%)",
            tooltip = "各行の背面の暗い帯の濃さです。残り時間が少ない行の色味は、薄くしても見えるよう下限があります。",
            min = 20, max = 70, step = 5,
            getFunc = function() return zo_round(PTI.UI.GetBandOpacity(key) * 100) end,
            setFunc = function(value) PTI.sv[svKey].bandOpacity = value / 100 end,
            width = "full",
        })
        table.insert(controls, {
            type = "checkbox",
            name = "残り時間バーを表示",
            tooltip = "各行の下の残り時間バーです。画面が混み合うときはOFFにできます。",
            getFunc = function() return PTI.UI.IsBarEnabled(key) end,
            setFunc = function(value) PTI.sv[svKey].showBar = value and true or false end,
        })
    end
    table.insert(controls, {
        type = "button",
        name = "位置・大きさをリセット",
        func = function()
            PTI.sv[svKey].point = CENTER
            PTI.sv[svKey].relPoint = CENTER
            PTI.sv[svKey].x = defaultPos.x
            PTI.sv[svKey].y = defaultPos.y
            PTI.sv[svKey].scale = 1.0
            PTI.UI.ApplyPosition(key)
        end,
    })
end

--------------------------------------------------------------------------
-- UI①・UI②共通の「登録(表示するバフ/デバフ)」セクションを組み立てるヘルパー
--------------------------------------------------------------------------
local function BuildWatchControls(controls, kind, pendingReference)
    local kindLabel = (kind == "debuff") and "デバフ" or "バフ"

    table.insert(controls, { type = "header", name = "任意登録(自動検知で拾えない効果を追加したい場合のみ)" })
    table.insert(controls, {
        type = "description",
        text = string.format(
            "手順: ①上の「敵のバフ/デバフを学習」をONにする ②戦闘や模擬戦で敵に%sを見せてもらう ③少し待つと下のドロップダウンに候補が出るので選ぶだけで登録完了。",
            kindLabel),
    })
    table.insert(controls, {
        type = "dropdown",
        name = "検出された候補から選んで登録",
        choices = { "(候補なし。学習モードON後に対象の効果を表示させてください)" },
        choicesValues = { "" },
        getFunc = function() return "" end,
        setFunc = function(value)
            if value == "" or value == nil then return end
            if PTI.Target and PTI.Target.RegisterPendingById then
                local ok, name = PTI.Target.RegisterPendingById(kind, value)
                if ok then
                    d(string.format("|c55CCFF[PvPTargetInfo]|r \"%s\" を登録しました。", name))
                end
            end
        end,
        reference = pendingReference,
        width = "full",
    })
    table.insert(controls, {
        type = "editbox",
        name = "登録リスト (id:名前:1,id:名前:0,...) ※1=表示ON/0=OFF、削除もここで行う",
        getFunc = function() return SerializeWatchList(kind) end,
        setFunc = function(value) DeserializeWatchList(kind, value) end,
        isMultiline = true,
        width = "full",
    })
    table.insert(controls, {
        type = "button",
        name = "登録リストを全て削除",
        func = function() PTI.Target.ClearWatch(kind) end,
    })
end

function PTI.Settings.Initialize()
    -- LibAddonMenu-2.0が読み込まれていない場合は何もしない
    -- (万一ライブラリ側の問題があっても本体機能は動き続けるようにするため)
    local LAM = LibAddonMenu2
    if not LAM then
        d("|cFF5555[PvPTargetInfo]|r LibAddonMenu-2.0が見つからないため、設定パネルは利用できません。/pti コマンドで設定してください。")
        return
    end

    local panelData = {
        type = "panel",
        name = "PvPTargetInfo",
        displayName = "PvPTargetInfo",
        author = "Bucketmore",
        version = PTI.version,
        slashCommand = "/pti",
        registerForRefresh = true,
        registerForDefaults = false,
    }
    local lamPanel = LAM:RegisterAddonPanel("PTI_LAM_Panel", panelData)
    -- v2.5.0: 設定画面を開いた時に、Proc CDの登録一覧・履歴表示を最新にする
    -- v2.5.1: 開いている間はUI①〜④(パネル表示ONのもの)をサンプル自動表示し、閉じたら元に戻す。
    --   PTI.UI.SetSettingsOpenは保存しない一時フラグで、「プレビュー表示」チェックの値は変えない。
    --   閉じるイベントが届かない場合は、通常プレイ画面へ戻った時にUI側で解除される。
    --   (手動の「プレビュー表示」チェックは保険として残す)
    if CALLBACK_MANAGER and CALLBACK_MANAGER.RegisterCallback then
        CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(panel)
            if panel ~= lamPanel then return end
            if PTI.Settings.RefreshCdUI then PTI.Settings.RefreshCdUI() end
            if PTI.UI and PTI.UI.SetSettingsOpen then PTI.UI.SetSettingsOpen(true) end
            -- v2.6.3: 開いた直後に装備中セットの一覧・選択肢を最新にする(ボタン操作を不要にする)
            zo_callLater(function()
                if PTI.Settings.RefreshCdUI then PTI.Settings.RefreshCdUI() end
                if PTI.Settings.RefreshThreatUI then PTI.Settings.RefreshThreatUI() end
            end, 300)
        end)
        CALLBACK_MANAGER:RegisterCallback("LAM-PanelClosed", function(panel)
            if panel ~= lamPanel then return end
            if PTI.UI and PTI.UI.previewFromSettings then
                PTI.UI.EndPreview()
                PTI.UI.RefreshVisibility()
            end
            if PTI.UI and PTI.UI.SetSettingsOpen then PTI.UI.SetSettingsOpen(false) end
        end)
    end

    -- v2.0.7: 設定画面を「基本 → 検知 → 表示の残し方 → パネル①〜④ → 詳細設定」の順に整理。
    -- 設定キー・保存値は従来のまま(並びと説明文だけ変更)。
    local optionsTable = {
        { type = "header", name = "基本設定" },
        {
            type = "description",
            text = "①敵のバフ ②敵のデバフ ③自分のCondition ④自分のProc CD の4つのパネルと、⑤石化・腐食鎧の警告を表示します。",
        },
        {
            type = "checkbox",
            name = "アドオンを有効にする",
            tooltip = "OFFにするとすべてのパネルが非表示になります。",
            getFunc = function() return PTI.sv.enabled end,
            setFunc = function(value)
                PTI.sv.enabled = value
                if PTI.Target and PTI.Target.ForceRefresh then PTI.Target.ForceRefresh() end
                if PTI.ProcCD and PTI.ProcCD.Sync then PTI.ProcCD.Sync() end
                PTI.UI.RefreshVisibility()
            end,
        },
        {
            type = "checkbox",
            name = "プレビュー表示(サンプルデータで位置・大きさを確認)",
            tooltip = "ONにすると、ターゲットが居なくてもパネルにサンプルデータが表示されます。設定画面を閉じると自動でOFFになります。",
            getFunc = function() return PTI.sv.previewMode end,
            setFunc = function(value)
                PTI.sv.previewMode = value
                PTI.UI.previewFromSettings = value and true or false
                PTI.UI.RefreshVisibility()
            end,
        },
    }

    ----------------------------------------------------------------------
    -- 検知設定
    ----------------------------------------------------------------------
    table.insert(optionsTable, { type = "header", name = "検知設定" })
    table.insert(optionsTable, {
        type = "description",
        text = "敵プレイヤーのみ検知します(固定)。味方・NPCは表示しません。\n"
            .. "◆自動検知: 状態異常(CC)とMajor/Minor(強/弱)系の重要な効果だけ表示\n"
            .. "◆全表示: 食事・マウント等の背景バフ以外をほぼ全て表示(件数が増えます)",
    })
    table.insert(optionsTable, {
        type = "dropdown",
        name = "検知方式",
        choices = { "自動検知(既定)", "全表示" },
        choicesValues = { "auto", "all" },
        getFunc = function() return PTI.sv.detectionMode or "auto" end,
        setFunc = function(value)
            PTI.sv.detectionMode = value
            if PTI.Target and PTI.Target.ForceRefresh then PTI.Target.ForceRefresh() end
        end,
    })
    table.insert(optionsTable, {
        type = "checkbox",
        name = "自動検知を有効にする",
        tooltip = "自動検知モードのときだけ有効です。OFFにすると、①②パネルで登録した効果だけを表示します。",
        getFunc = function() return PTI.sv.autoDetect.enabled end,
        setFunc = function(value)
            PTI.sv.autoDetect.enabled = value
            if PTI.Target and PTI.Target.ForceRefresh then PTI.Target.ForceRefresh() end
        end,
        disabled = function() return PTI.sv.detectionMode == "all" end,
    })
    table.insert(optionsTable, {
        type = "slider",
        name = "全表示モード: これより長い(秒)効果は背景バフとして除外",
        tooltip = "全表示モードのときだけ使う、食事・マウント速度等の長時間バフを除外する秒数です。状態異常(CC)とMajor/Minor系は、この設定に関係なく必ず表示します。",
        min = 30, max = 600, step = 10,
        getFunc = function() return (PTI.sv.showAll and PTI.sv.showAll.hideLongerThan) or 120 end,
        setFunc = function(value)
            PTI.sv.showAll = PTI.sv.showAll or {}
            PTI.sv.showAll.hideLongerThan = value
            if PTI.Target and PTI.Target.ForceRefresh then PTI.Target.ForceRefresh() end
        end,
        width = "full",
    })

    ----------------------------------------------------------------------
    -- 表示の残し方
    ----------------------------------------------------------------------
    table.insert(optionsTable, { type = "header", name = "表示の残し方" })
    table.insert(optionsTable, {
        type = "slider",
        name = "ターゲット解除後にパネルを保持する秒数 (0.1秒単位)",
        tooltip = "敵からカーソルが外れた後も、指定した秒数だけ直前の情報を表示し続けます。PvPでパネルがチラつくのを防ぎます。",
        min = 0, max = 50, step = 1,
        getFunc = function() return zo_round((PTI.sv.holdDuration or 1.0) * 10) end,
        setFunc = function(value) PTI.sv.holdDuration = value / 10 end,
        width = "full",
    })
    table.insert(optionsTable, {
        type = "slider",
        name = "消えた効果を残す秒数 (0.1秒単位、0=残さない)",
        tooltip = "効果が終了・解除された直後、その行を灰色の「(終了)」「(消失)」で指定秒数だけ残します。残り時間は表示せず、有効な効果より下に並びます。",
        min = 0, max = 100, step = 5,
        getFunc = function() return zo_round((PTI.sv.lingerDuration or 2.0) * 10) end,
        setFunc = function(value)
            PTI.sv.lingerDuration = value / 10
            if PTI.Target and PTI.Target.ForceRefresh then PTI.Target.ForceRefresh() end
        end,
        width = "full",
    })

    ----------------------------------------------------------------------
    -- パネル設定(サブメニュー①〜④。各パネルの表示ON/OFF・位置・大きさ)
    ----------------------------------------------------------------------
    table.insert(optionsTable, { type = "header", name = "パネル設定" })
    table.insert(optionsTable, {
        type = "description",
        text = "各パネルの表示ON/OFF・位置・大きさを設定します。パネルをOFFにすると、その検知処理も止まります。",
    })

    ----------------------------------------------------------------------
    -- サブメニュー①: 敵の重要バフ
    ----------------------------------------------------------------------
    local buffControls = {}
    table.insert(buffControls, {
        type = "description",
        text = "敵にかかっている「重要なバフ」を表示するパネルです。",
    })
    BuildPanelControls(buffControls, "buff", "buffUI", { x = -180, y = -250 })
    table.insert(buffControls, {
        type = "dropdown",
        name = "表示するタイミング",
        tooltip = "戦闘中のみ: 戦闘に入ると表示します。常時: 戦闘前でも、敵プレイヤーに照準を合わせると確認できます。",
        choices = { "戦闘中のみ(既定)", "常時" },
        choicesValues = { "combat", "always" },
        getFunc = function() return PTI.sv.buffUI.displayMode or "combat" end,
        setFunc = function(value)
            PTI.sv.buffUI.displayMode = value
            PTI.UI.RefreshVisibility()
        end,
    })
    -- v2.1.0: 敵BUFF表示に関する注意書き(文言はv2.0.8から不変。表示のみで検知ロジック・設定値には無関係)。
    -- 暗く読みにくかったため、明るい白(#F2F2F2)の色コードで囲み、設定項目より上
    -- (説明文の直後)へ移動した。直後に空行の説明を1つ挟み、設定項目との余白を確保する。
    table.insert(buffControls, 2, {
        type = "description",
        text = "|cF2F2F2" .. "【ご注意】敵プレイヤーのBUFF情報は、ゲーム側のAPI制限や取得仕様により、表示できる環境が制限される場合があります。\n\n現在の確認では、決闘(Duel)では表示されますが、バトルグラウンド(BG)およびシロディール(Cyrodiil)では表示されないことを確認しています。\n\nゲーム側の仕様変更により、今後動作が変わる可能性があります。" .. "|r",
        width = "full",
    })
    table.insert(buffControls, 3, { type = "description", text = " ", width = "full" })
    BuildWatchControls(buffControls, "buff", "PTI_BuffPendingDropdown")
    table.insert(optionsTable, {
        type = "submenu",
        name = "① 敵の重要バフパネル",
        controls = buffControls,
    })

    ----------------------------------------------------------------------
    -- サブメニュー②: 敵の重要デバフ
    ----------------------------------------------------------------------
    local debuffControls = {}
    table.insert(debuffControls, {
        type = "description",
        text = "敵にかかっている「重要なデバフ(状態異常等)」を表示するパネルです。",
    })
    BuildPanelControls(debuffControls, "debuff", "debuffUI", { x = 180, y = -250 })
    table.insert(debuffControls, {
        type = "dropdown",
        name = "表示するタイミング",
        tooltip = "戦闘中のみ: 戦闘に入ると表示します。常時: 戦闘前でも、敵プレイヤーに照準を合わせると確認できます。",
        choices = { "戦闘中のみ(既定)", "常時" },
        choicesValues = { "combat", "always" },
        getFunc = function() return PTI.sv.debuffUI.displayMode or "combat" end,
        setFunc = function(value)
            PTI.sv.debuffUI.displayMode = value
            PTI.UI.RefreshVisibility()
        end,
    })
    BuildWatchControls(debuffControls, "debuff", "PTI_DebuffPendingDropdown")
    table.insert(optionsTable, {
        type = "submenu",
        name = "② 敵の重要デバフパネル",
        controls = debuffControls,
    })

    ----------------------------------------------------------------------
    -- サブメニュー③: 自分のCondition(旧称Proc)
    ----------------------------------------------------------------------
    local procControls = {}
    table.insert(procControls, {
        type = "description",
        text = "自分が使っているセット効果(発動型Proc)の発動状態・残り時間に加えて、自分に付与されたデバフ(敵のデバフ自動検知と同じ判定方法)も自動で表示するパネルです。",
    })
    BuildPanelControls(procControls, "proc", "procUI", { x = 0, y = -80 })
    -- v2.5.1: 表示モードと隠すまでの猶予(表示だけの設定。Conditionの検知は止めない)
    table.insert(procControls, {
        type = "dropdown",
        name = "表示モード",
        tooltip = "常時表示: 戦闘外でも表示します。戦闘終了後は非表示: 戦闘終了の数秒後にパネルを隠し、次の戦闘開始で即再表示します。スタック系のバフが戦闘後も残って表示され続ける場合に使います。",
        choices = { "常時表示", "戦闘終了後は非表示(既定)" },
        choicesValues = { "always", "combat" },
        getFunc = function() return PTI.sv.procUI.displayMode or "combat" end,
        setFunc = function(value)
            PTI.sv.procUI.displayMode = value
            if PTI.UI and PTI.UI.ApplyProcMode then PTI.UI.ApplyProcMode() end
        end,
    })
    table.insert(procControls, {
        type = "slider",
        name = "非表示にするまでの猶予(秒)",
        tooltip = "戦闘終了からパネルを隠すまでの秒数です。猶予の間に再び戦闘に入れば隠しません。「戦闘終了後は非表示」の時だけ有効です。",
        min = 0, max = 30, step = 1,
        getFunc = function() return PTI.sv.procUI.hideDelay or 5 end,
        setFunc = function(value) PTI.sv.procUI.hideDelay = value end,
        width = "full",
    })

    table.insert(procControls, { type = "header", name = "登録(セット効果Proc)" })
    table.insert(procControls, {
        type = "description",
        text = "自分へのデバフは登録不要で自動的に表示されます。セット効果Proc等を追加で表示したい場合は、一番下の「登録するCondition」欄にAbilityIdの番号を入力するだけで登録完了です。AbilityIdが分からない場合は、下の学習モードをONにして戦闘でセット効果を1回発動させると、チャットや候補ドロップダウンにIDが表示されます。",
    })
    table.insert(procControls, {
        type = "checkbox",
        name = "自分のバフを学習(Condition特定用)",
        getFunc = function() return PTI.sv.procs.debugLearnMode end,
        setFunc = function(value)
            PTI.sv.procs.debugLearnMode = value
            if value and PTI.Procs and PTI.Procs.seenProcAbilityIds then
                ZO_ClearTable(PTI.Procs.seenProcAbilityIds)
            end
        end,
    })
    table.insert(procControls, {
        type = "dropdown",
        name = "検出された候補から選んで登録",
        choices = { "(候補なし。学習モードON後にセット効果を発動させてください)" },
        choicesValues = { "" },
        getFunc = function() return "" end,
        setFunc = function(value)
            if value == "" or value == nil then return end
            if PTI.Procs and PTI.Procs.RegisterPendingById then
                local ok, name = PTI.Procs.RegisterPendingById(value)
                if ok then
                    d(string.format("|c55CCFF[PvPTargetInfo]|r Condition \"%s\" を登録しました。", name))
                end
            end
        end,
        reference = "PTI_ProcPendingDropdown",
        width = "full",
    })
    table.insert(procControls, {
        type = "description",
        text = "AbilityIdの番号を入力するだけで登録完了です(カンマ区切りで複数登録可、例: 61906,12345)。名前は自動で取得されるため入力不要です。登録後は欄の表示が「番号:名前」に変わり、何を登録したか一目で分かるようになります。",
    })
    table.insert(procControls, {
        type = "editbox",
        name = "登録するCondition AbilityId (カンマ区切り)",
        -- v1.4.15で修正: 以前は番号だけを表示していたため、何を登録したのか
        -- 見返しても分からないという報告があった。保存形式(番号だけの
        -- カンマ区切り)自体は変更せず、表示するときだけGetAbilityNameで
        -- 名前を引いて「番号:名前」の形に整形する。
        getFunc = function()
            local text = PTI.sv.procConfig.idsText or ""
            local parts = {}
            for idStr in string.gmatch(text, "[^,]+") do
                local id = tonumber((idStr:match("^%s*(%d+)%s*$")))
                if id then
                    local name = GetAbilityName(id)
                    if not name or name == "" then name = "?" end
                    table.insert(parts, string.format("%d:%s", id, name))
                end
            end
            return table.concat(parts, ",")
        end,
        -- 保存時は「番号:名前」で入力されても番号部分だけを取り出して保存する。
        -- 名前部分は常にGetAbilityNameで再取得するため、入力された名前の
        -- 綴りは無視してよい(番号さえ合っていれば動作する)。
        setFunc = function(value)
            local ids = {}
            for token in string.gmatch(value or "", "[^,]+") do
                local idStr = token:match("(%d+)")
                if idStr then table.insert(ids, idStr) end
            end
            PTI.sv.procConfig.idsText = table.concat(ids, ",")
            if PTI.Procs and PTI.Procs.RebuildKnownProcs then PTI.Procs.RebuildKnownProcs() end
        end,
        isMultiline = true,
        width = "full",
    })
    table.insert(optionsTable, {
        type = "submenu",
        name = "③ 自分のConditionパネル",
        controls = procControls,
    })

    ----------------------------------------------------------------------
    -- サブメニュー④: 自分のProc CD(v2.6.3で簡素化)
    --   ① 装備中セットの状態 → ② セットごとの表示ON/OFF → ③ 表示設定
    --   手動登録・履歴・自動学習の操作は設定画面から外した(内部機能とチャットコマンドは残す)。
    ----------------------------------------------------------------------
    local GRAY = "|cDDDDDD"
    local cdControls = {}
    local form = PTI.Settings.cdForm
    local function refreshCd() if PTI.Settings.RefreshCdUI then PTI.Settings.RefreshCdUI() end end
    local function CDCall(fn, ...)
        local CD = PTI.ProcCD
        if CD and CD[fn] then return CD[fn](...) end
        return false, "Proc CD機能が読み込まれていません。"
    end

    table.insert(cdControls, { type = "header", name = "① 装備中セットの状態" })
    table.insert(cdControls, {
        type = "description",
        text = GRAY .. "登録や入力は不要です。発動を検知できたセットだけ、自動で表示されます。|r",
    })
    table.insert(cdControls, {
        type = "button",
        name = "一覧を更新",
        tooltip = "装備を変えた後や、戦闘でセット効果を発動させた後に押すと、下の一覧が最新になります。",
        func = function() refreshCd() end,
        width = "full",
    })
    table.insert(cdControls, {
        type = "editbox",
        name = "装備中セットごとの状態",
        tooltip = "[表示OK]=発動を確認済み、または検知用の登録済み / [待機中]=発動を検知できれば表示 / [学習中]=候補を観察中(根拠が揃うと自動登録) / [表示不可]=ICD秒数が不明、または対象ごとのCDのため表示できません / [対象外]=ICDの記載が無いセット / [OFF]=表示しない設定\n\nこのパネルは「次に再発動できるまでの待ち時間(ICD)」を表示します。③Conditionは「今、自分に付いている効果」を表示します。ダメージや召喚だけのセットは、検知できない場合があります。",
        reference = "PTI_CD_SetStatus",
        isMultiline = true,
        isExtraWide = true,
        readOnly = true,
        getFunc = function() return CDCall("FormatSetStatus") or "" end,
        setFunc = function() end,
        width = "full",
    })

    -- v2.7.1: 選択肢の表は設定画面を作る時点で中身を入れておき、以後は中身だけ入れ替える
    -- (読み込み直後は装備情報が未確定の場合があるため、ここでは仮の1件だけ入れ、設定画面を開いた時に入れ替える)
    PTI.Settings.cdToggleLabels = { "(装備中のセットがありません)" }
    PTI.Settings.cdToggleValues = { "" }
    table.insert(cdControls, { type = "header", name = "② セットごとの表示ON/OFF" })
    table.insert(cdControls, {
        type = "dropdown",
        name = "セットを選ぶ",
        tooltip = "装備中のセットが並びます。OFFにしているセットには(OFF)が付きます。装備を変えた後は、上の「一覧を更新」を押してください。",
        reference = "PTI_CD_ToggleDd",
        choices = PTI.Settings.cdToggleLabels,
        choicesValues = PTI.Settings.cdToggleValues,
        getFunc = function() return form.toggleKey or "" end,
        setFunc = function(value)
            form.toggleKey = value
            refreshCd()
        end,
        width = "full",
    })
    table.insert(cdControls, {
        type = "checkbox",
        name = "このセットを表示する",
        tooltip = "OFFにすると、選んだセットのCDはこのパネルに出なくなります。計測や学習は続きます。",
        reference = "PTI_CD_ToggleCb",
        getFunc = function() return CDCall("IsSetEnabled", form.toggleKey) ~= false end,
        setFunc = function(value)
            CDCall("SetSetEnabled", form.toggleKey, value)
            refreshCd()
        end,
        width = "full",
    })

    table.insert(cdControls, { type = "header", name = "③ 表示設定" })
    table.insert(cdControls, {
        type = "description",
        text = GRAY .. "設定画面を開いている間は、実際の表示位置にサンプルが出ます。スライダーに合わせて動きます。|r",
    })
    BuildPanelControls(cdControls, "cd", "cdUI", { x = 0, y = -450 })
    table.insert(cdControls, {
        type = "dropdown",
        name = "表示モード",
        tooltip = "常時表示: 戦闘外でも表示します。戦闘終了後は非表示: 戦闘終了の数秒後にパネルを隠し、次の戦闘開始で再表示します。隠れている間もCDの計測は続きます。",
        choices = { "常時表示(既定)", "戦闘終了後は非表示" },
        choicesValues = { "always", "combat" },
        getFunc = function() return PTI.sv.cdUI.displayMode or "always" end,
        setFunc = function(value)
            PTI.sv.cdUI.displayMode = value
            if PTI.ProcCD and PTI.ProcCD.ApplyDisplayMode then PTI.ProcCD.ApplyDisplayMode() end
        end,
    })
    table.insert(cdControls, {
        type = "slider",
        name = "表示間隔",
        tooltip = "行と行の間の余白です。",
        min = 0, max = 20, step = 1,
        getFunc = function() return PTI.sv.cdUI.rowGap or 0 end,
        setFunc = function(value)
            PTI.sv.cdUI.rowGap = value
            PTI.UI.ApplyFontSize("cd")
        end,
        width = "full",
    })
    table.insert(cdControls, {
        type = "checkbox",
        name = "READY表示",
        tooltip = "ONにすると、CD終了後に「READY」を表示します。OFFにするとCD終了後は非表示になります。",
        getFunc = function() return PTI.sv.cd.showReady ~= false end,
        setFunc = function(value) PTI.sv.cd.showReady = value end,
    })

    table.insert(optionsTable, {
        type = "submenu",
        name = "④ 自分のProc CDパネル",
        controls = cdControls,
    })

    ----------------------------------------------------------------------
    -- ⑤ 脅威警告(石化・腐食鎧)v2.7.0
    --   UI①〜④とは独立した表示枠。設定を開いている間は実際の位置にサンプルが出る。
    ----------------------------------------------------------------------
    local thControls = {}
    local function TH() return PTI.Threat end
    local function thRefresh() if PTI.Settings.RefreshThreatUI then PTI.Settings.RefreshThreatUI() end end
    local function thApply()
        if TH() and TH().RefreshVisibility then TH().RefreshVisibility() end
    end

    table.insert(thControls, {
        type = "description",
        text = "石化(Petrify/ファシライズ)と腐食鎧(Corrosive Armor)を、AbilityIdと技名で検知して警告します。「撃たれる前」ではなく、自分に効果やダメージが入った時点の警告です。",
    })
    table.insert(thControls, {
        type = "checkbox",
        name = "脅威警告を有効にする",
        tooltip = "OFFにすると、検知も表示も止まります(負荷もゼロになります)。",
        getFunc = function() return PTI.sv.threatUI.enabled ~= false end,
        setFunc = function(value)
            PTI.sv.threatUI.enabled = value
            if TH() and TH().Sync then TH().Sync() end
        end,
    })
    table.insert(thControls, {
        type = "checkbox",
        name = "石化を警告する(石化/ファシライズ)",
        tooltip = "自分に石化の効果が付いた時に、大きな表示と警告音で知らせます。効果までの猶予が短いと、警告が間に合わないことがあります。",
        getFunc = function() return PTI.sv.threat.petrify ~= false end,
        setFunc = function(value) PTI.sv.threat.petrify = value end,
    })
    table.insert(thControls, {
        type = "checkbox",
        name = "腐食鎧を警告する",
        tooltip = "自分にオーラのダメージが入った時(範囲内)と、照準を合わせた敵が使用中になった時に知らせます。表示は約10秒のカウントダウンです。",
        getFunc = function() return PTI.sv.threat.corrosive ~= false end,
        setFunc = function(value) PTI.sv.threat.corrosive = value end,
    })
    table.insert(thControls, {
        type = "slider",
        name = "石化の警告を出しておく秒数",
        min = 1, max = 6, step = 1,
        getFunc = function() return PTI.sv.threat.petrifySec or 3 end,
        setFunc = function(value) PTI.sv.threat.petrifySec = value end,
        width = "full",
    })

    -- v2.7.1: 警告音の選択肢は、この時点で確定させる(後から更新する方式はPS5で反映されなかった)
    local thSoundLabels, thSoundValues = { "(使える警告音がありません)" }, { "" }
    if TH() and TH().GetSoundChoices then
        local ok, labels, values = pcall(TH().GetSoundChoices)
        if ok and type(labels) == "table" and #labels > 0 then thSoundLabels, thSoundValues = labels, values end
    end
    table.insert(thControls, { type = "header", name = "警告音" })
    table.insert(thControls, {
        type = "checkbox",
        name = "警告音を鳴らす",
        getFunc = function() return PTI.sv.threat.sound ~= false end,
        setFunc = function(value) PTI.sv.threat.sound = value end,
    })
    table.insert(thControls, {
        type = "dropdown",
        name = "警告音の種類",
        tooltip = string.format("使える警告音は%d種類です。PS5で実際に聞こえるかは未検証です。下の「警告音を試し鳴らし」で確認してください。", #thSoundValues),
        choices = thSoundLabels,
        choicesValues = thSoundValues,
        getFunc = function()
            local v = PTI.sv.threat.soundName
            if type(v) ~= "string" or v == "" then v = thSoundValues[1] end
            return v
        end,
        setFunc = function(value) PTI.sv.threat.soundName = value end,
        width = "full",
    })
    table.insert(thControls, {
        type = "button",
        name = "警告音を試し鳴らし",
        func = function() if TH() and TH().TestSound then TH().TestSound() end end,
        width = "full",
    })

    table.insert(thControls, { type = "header", name = "表示位置・大きさ" })
    table.insert(thControls, {
        type = "description",
        text = "設定画面を開くとサンプルが実際の表示位置に出ます。見えない時は下のボタンで切り替え、画面の裏に隠れている時は横位置(X)を右へ動かしてください。",
    })
    table.insert(thControls, {
        type = "button",
        name = "サンプル表示 ON/OFF",
        tooltip = "押すたびに、画面のサンプル表示を出したり隠したりします。押すとチャットに現在の状態が出ます。設定画面を開くと自動でONになり、閉じるとOFFに戻ります。",
        func = function() if TH() and TH().ToggleSample then TH().ToggleSample() end end,
        width = "full",
    })
    table.insert(thControls, {
        type = "slider",
        name = "横位置 (X)",
        tooltip = "マイナスで画面左へ、プラスで画面右へ動きます。",
        min = -800, max = 800, step = 5,
        getFunc = function() return PTI.sv.threatUI.x or 0 end,
        setFunc = function(value)
            PTI.sv.threatUI.x = value
            if TH() and TH().ApplyPosition then TH().ApplyPosition() end
        end,
        width = "full",
    })
    table.insert(thControls, {
        type = "slider",
        name = "縦位置 (Y)",
        tooltip = "マイナスで画面上へ、プラスで画面下へ動きます。",
        min = -800, max = 800, step = 5,
        getFunc = function() return PTI.sv.threatUI.y or -250 end,
        setFunc = function(value)
            PTI.sv.threatUI.y = value
            if TH() and TH().ApplyPosition then TH().ApplyPosition() end
        end,
        width = "full",
    })
    table.insert(thControls, {
        type = "slider",
        name = "大きさ (%)",
        min = 50, max = 200, step = 5,
        getFunc = function() return zo_round((PTI.sv.threatUI.scale or 1.0) * 100) end,
        setFunc = function(value)
            PTI.sv.threatUI.scale = value / 100
            if TH() and TH().ApplyPosition then TH().ApplyPosition() end
        end,
        width = "full",
    })
    table.insert(thControls, {
        type = "slider",
        name = "文字サイズ",
        min = 14, max = 48, step = 1,
        getFunc = function() return PTI.sv.threatUI.fontSize or 28 end,
        setFunc = function(value)
            PTI.sv.threatUI.fontSize = value
            if TH() and TH().ApplyFontSize then TH().ApplyFontSize() end
        end,
        width = "full",
    })
    table.insert(thControls, {
        type = "button",
        name = "位置・大きさをリセット",
        func = function()
            local sv = PTI.sv.threatUI
            sv.point, sv.relPoint, sv.x, sv.y, sv.scale, sv.fontSize = CENTER, CENTER, 0, -250, 1.0, 28
            if TH() then
                if TH().ApplyPosition then TH().ApplyPosition() end
                if TH().ApplyFontSize then TH().ApplyFontSize() end
            end
            thApply()
        end,
        width = "full",
    })

    table.insert(thControls, { type = "header", name = "検知ログ(診断)" })
    table.insert(thControls, {
        type = "description",
        text = "警告が出ない時の原因確認用です。自分に入ったCC(スタン等)の技名とID、検知した経路が残ります。下段の「対象外の被ダメージ」には、警告対象外だった技の名前とIDが残ります。",
    })
    table.insert(thControls, {
        type = "button",
        name = "ログを更新",
        func = function() thRefresh() end,
        width = "half",
    })
    table.insert(thControls, {
        type = "button",
        name = "ログを消去",
        func = function()
            if TH() and TH().ClearLog then TH().ClearLog() end
            thRefresh()
        end,
        width = "half",
    })
    table.insert(thControls, {
        type = "editbox",
        name = "検知ログ(新しい順・最大12件)",
        reference = "PTI_TH_Log",
        isMultiline = true,
        isExtraWide = true,
        readOnly = true,
        getFunc = function() return TH() and TH().FormatLog and TH().FormatLog() or "" end,
        setFunc = function() end,
        width = "full",
    })

    table.insert(optionsTable, {
        type = "submenu",
        name = "⑤ 脅威警告(石化・腐食鎧)",
        controls = thControls,
    })

    ----------------------------------------------------------------------
    -- 詳細設定(学習モード・デバッグ)。通常は触らなくてよい項目を
    -- 1つのサブメニューにまとめた(v2.0.7)。
    ----------------------------------------------------------------------
    local detailControls = {}
    ----------------------------------------------------------------------
    -- 学習モード(敵バフ/デバフ側)は、UI①・UI②どちらの候補にも影響するため
    -- トップレベルに置いておく(サブメニューが違っても同じ1つのスイッチ)。
    ----------------------------------------------------------------------
    table.insert(detailControls, { type = "header", name = "AbilityId学習モード(上級者向け)" })
    table.insert(detailControls, {
        type = "description",
        text = "表示させたい敵のバフ/デバフのAbilityIdを特定するモードです。ONにするとチャットに生データが出ます。自動検知が既定でONなので、通常は不要です。",
    })
    table.insert(detailControls, {
        type = "checkbox",
        name = "敵のバフ/デバフを学習(任意登録の候補作成用)",
        getFunc = function() return PTI.sv.procs.debugLearnModeTarget end,
        setFunc = function(value)
            PTI.sv.procs.debugLearnModeTarget = value
            if value and PTI.Target and PTI.Target.seenTargetAbilityIds then
                ZO_ClearTable(PTI.Target.seenTargetAbilityIds)
            end
        end,
    })

    ----------------------------------------------------------------------
    -- v1.4.6で追加: 検知パイプラインのデバッグログ
    -- 学習モード(上記)は「登録候補を探す」ためのものだが、こちらは
    -- 「自動検知が実際にUIまで正しく届いているか」を1件ずつ確認するための
    -- 純粋なデバッグ表示。既定OFFで、通常プレイでは一切ログを出さない。
    ----------------------------------------------------------------------
    table.insert(detailControls, { type = "header", name = "検知パイプラインのデバッグログ(開発者向け)" })
    table.insert(detailControls, {
        type = "description",
        text = "ONにすると、検知の各段階(対象取得→重要判定→表示データ登録→UI描画)をチャットに出力します。表示されない原因の切り分け専用です。実戦中は必ずOFFにしてください。",
    })
    table.insert(detailControls, {
        type = "checkbox",
        name = "検知パイプラインのデバッグログを有効にする",
        getFunc = function() return PTI.sv.debug.pipelineTrace end,
        setFunc = function(value) PTI.sv.debug.pipelineTrace = value end,
    })

    table.insert(optionsTable, {
        type = "submenu",
        name = "詳細設定(学習・デバッグ)",
        controls = detailControls,
    })

    LAM:RegisterOptionControls("PTI_LAM_Panel", optionsTable)
end
