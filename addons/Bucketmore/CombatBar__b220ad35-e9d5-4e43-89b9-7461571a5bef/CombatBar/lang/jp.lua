-- Japanese translations
local strings =
{

    CBAR_SUBMENU_GENERAL = "|cFFFACD一般|r",
    CBAR_SUBMENU_CUSTOMUI = "|cFFFACDUIカスタマイズ|r",
    CBAR_SUBMENU_TIMER = "|cFFFACDタイマー表示|r",
    CBAR_SUBMENU_TIMERKB = "|cFFFACDキーボードUI|r",
    CBAR_SUBMENU_DECIMALS = "|cFFFACDタイマー小数点|r",
    CBAR_SUBMENU_MISC = "|cFFFACDその他|r",

    -- Timer descriptions
    CBAR_SUBMENU_TIMER_DESC = "タイマー、スタック、ターゲットカウントの表示サイズと位置を調整できます。\n設定はキーボードUIとゲームパッドUIでそれぞれ個別に設定でき、現在のUIモードに関係なく変更できます。\nタイマーの小数点オプションは両方のUIモードに適用されます",
    CBAR_SUBMENU_TIMERKB_DESC = "キーボードUIのタイマー表示設定",
    CBAR_SUBMENU_STACKKB_DESC = "キーボードUIのスタックカウンター表示設定",
    CBAR_SUBMENU_TARGETKB_DESC = "キーボードUIのターゲットカウンター表示設定",

    -- Categories
    CBAR_CAT_FBVISUAL = "[ |cffdf80フロントバーの表示|r ]",
    CBAR_CAT_BBVISUAL = "[ |cffdf80バックバーの表示|r ]",
    CBAR_CAT_HOTKEY = "[ |cffdf80ホットキーテキスト|r ]",
    CBAR_CAT_FRAMES = "[ |cffdf80ボタンフレーム|r ]",
    CBAR_CAT_HIGHLIGHT = "[ |cffdf80アクティブスキルのハイライト|r ]",
    CBAR_CAT_ARROW = "[ |cffdf80アクティブバーの矢印|r ]",
    CBAR_CAT_MARKER = "[ |cffdf80敵マーカー|r ]",
    CBAR_CAT_DEBUG = "[ |cffdf80デバッグ|r ]",

    -- Category descriptions
    CBAR_CAT_FRAMES_DESC = "キーボードUIのみ。",
    CBAR_CAT_ARROW_DESC = "矢印表示ボタンをクリックした後、武器を切り替えて変更を反映させてください。",
    CBAR_CAT_MARKER_DESC = "はい... これはUntauntedから完全に拝借しました。",

    -- Alpha settings
    CBAR_ALPHA_NAME = "非アクティブバーの透明度",
    CBAR_ALPHA_TT = "高い値 = より不透明。\n低い値 = より透明。",

    CBAR_APPLY_ACTIVE_ALPHA_NAME = "アクティブバーの透明度を適用",
    CBAR_APPLY_ACTIVE_ALPHA_TT = "アクティブバーの透明度の上書きを許可します。ターゲット指定スキルが使用可能であることをベースゲームが示す方法と競合することに注意してください。",

    CBAR_APPLY_ACTIVE_DESAT_NAME = "アクティブバーの彩度を適用",
    CBAR_APPLY_ACTIVE_DESAT_TT = "アクティブバーの彩度/グレースケールの上書きを許可します。ターゲット指定スキルが使用可能であることをベースゲームが示す方法と競合することに注意してください。",

    CBAR_ALPHA_USABLE_NAME = "使用可能スキルの透明度",
    CBAR_ALPHA_USABLE_TT = "スキルが使用可能なときのアイコン不透明度。\n100はベースゲームの既定値です。",

    -- Desaturation settings
    CBAR_DESAT_NAME = "非アクティブバーの彩度",
    CBAR_DESAT_TT = "高い値 = よりグレー。\n低い値 = より色鮮やか。",

    CBAR_TINT_INACTIVE_NAME = "非アクティブバーの色調",
    CBAR_TINT_INACTIVE_TT = "非アクティブ（バック）バーのアイコン色調。\n白は色相を変えません。",

    CBAR_ALPHA_UNUSABLE_NAME = "使用不可スキルの透明度",
    CBAR_ALPHA_UNUSABLE_TT = "スキルが使用不可のときのアイコン不透明度。\n57はベースゲームの既定値です。",

    CBAR_DESAT_USABLE_NAME = "使用可能スキルの彩度",
    CBAR_DESAT_USABLE_TT = "スキルが使用可能なときのグレースケール。\n0はベースゲームの既定値です。",

    CBAR_DESAT_UNUSABLE_NAME = "使用不可スキルの彩度",
    CBAR_DESAT_UNUSABLE_TT = "スキルが使用不可のときのグレースケール。\n100はクールダウン時のベースゲーム既定値です。",

    CBAR_APPLY_ACTIVE_TINT_NAME = "アクティブバーのアイコン色調を適用",
    CBAR_APPLY_ACTIVE_TINT_TT = "アイコンの色調上書きを許可します。ベースゲームは多くの使用不可スキルに暗いグレーの色調（彩度ではなく）を使用します。",
    CBAR_TINT_USABLE_NAME = "使用可能スキルの色調",
    CBAR_TINT_USABLE_TT = "スキルが使用可能なときのアイコン色。\n白はベースゲームの既定値です。",
    CBAR_TINT_UNUSABLE_NAME = "使用不可スキルの色調",
    CBAR_TINT_UNUSABLE_TT = "スキルが使用不可のときのアイコン色。\n暗いグレー（30%）はコスト不足時のベースゲーム既定値です。",

    CBAR_OVERLAY_FRAME_ACTIVE_NAME = "アクティブバー フレームの透明度",
    CBAR_OVERLAY_BG_ACTIVE_NAME = "アクティブバー ボタン背景の透明度",
    CBAR_OVERLAY_FRAME_INACTIVE_NAME = "非アクティブバー フレームの透明度",
    CBAR_OVERLAY_BG_INACTIVE_NAME = "非アクティブバー ボタン背景の透明度",
    CBAR_BUTTON_BACKDROP_ALPHA_TT = "スキルアイコン背面の背景の不透明度。\n高い値 = より不透明。\n低い値 = より透明。",
    CBAR_FRAME_BORDER_ALPHA_TT = "ボタンフレームの不透明度。\nカスタムフレーム表示が有効な場合のみ適用されます。\n高い値 = より不透明。\n低い値 = より透明。",

    -- Hotkey settings
    CBAR_HOTKEY_NAME = "ホットキーを表示",
    CBAR_HOTKEY_TT = "アクションバーの下にホットキーを表示します。",

    -- Frame settings
    CBAR_FRAME_NAME = "フレームを表示",
    CBAR_FRAME_TT = "アクションバーのボタンの周りにフレームを表示します。",
    CBAR_FRAME_COLOR = "フレームの色",

    -- Highlight settings
    CBAR_HIGHLIGHT_NAME = "ハイライトを表示",
    CBAR_HIGHLIGHT_TT = "アクティブなスキルがハイライト表示されます。",
    CBAR_HIGHLIGHT_COLOR = "ハイライトの色",

    -- Arrow settings
    CBAR_ARROW_NAME = "矢印を表示",
    CBAR_ARROW_TT = "現在アクティブなバーの近くに矢印を表示します。",
    CBAR_ARROW_COLOR = "矢印の色",
    CBAR_ARROW_ADJUSTQS_NAME = "クイックスロットの位置を調整",
    CBAR_ARROW_ADJUSTQS_TT = "矢印が非表示の場合、クイックスロットをアクションバーに近づけます。\nキーボードUIのみ。",

    -- Timer font settings
    CBAR_TIMER_FONTKB_TT = "キーボードUIのタイマーフォント。",
    CBAR_TIMER_STYLEKB_TT = "キーボードUIのタイマー数字の縁取り効果。",
    CBAR_STACK_FONTKB_TT = "キーボードUIのスタックカウンターフォント。",
    CBAR_STACK_STYLEKB_TT = "キーボードUIのスタックカウンターの縁取り効果。",
    CBAR_TARGET_FONTKB_TT = "キーボードUIのターゲットカウンターフォント。",
    CBAR_TARGET_STYLEKB_TT = "キーボードUIのターゲットカウンターの縁取り効果。",

    -- Gamepad font settings
    CBAR_TIMER_FONTGP_TT = "ゲームパッドUIのタイマーフォント。",
    CBAR_TIMER_STYLEGP_TT = "ゲームパッドUIのタイマー数字の縁取り効果。",
    CBAR_STACK_FONTGP_TT = "ゲームパッドUIのスタックカウンターフォント。",
    CBAR_STACK_STYLEGP_TT = "ゲームパッドUIのスタックカウンターの縁取り効果。",
    CBAR_TARGET_FONTGP_TT = "ゲームパッドUIのターゲットカウンターフォント。",
    CBAR_TARGET_STYLEGP_TT = "ゲームパッドUIのターゲットカウンターの縁取り効果。",

    -- Timer settings
    CBAR_TIMER_FONT = "タイマーフォント",
    CBAR_TIMER_SIZE = "タイマーサイズ",
    CBAR_TIMER_STYLE = "タイマースタイル",
    CBAR_TIMER_Y_NAME = "タイマーの高さを調整",
    CBAR_TIMER_Y_TT = "タイマーを [<- 下] または [上 ->] に移動",

    -- Stack settings
    CBAR_STACK_FONT = "スタックカウンターフォント",
    CBAR_STACK_SIZE = "スタックカウンターサイズ",
    CBAR_STACK_STYLE = "スタックカウンタースタイル",
    CBAR_STACK_X_NAME = "スタックの位置を調整",
    CBAR_STACK_X_TT = "スタックカウンターを [<- 左] または [右 ->] に移動",

    -- Target settings
    CBAR_TARGET_FONT = "ターゲットカウンターフォント",
    CBAR_TARGET_SIZE = "ターゲットカウンターサイズ",
    CBAR_TARGET_STYLE = "ターゲットカウンタースタイル",
    CBAR_TARGET_X_NAME = "ターゲットの位置を調整",
    CBAR_TARGET_X_TT = "ターゲットカウンターを [<- 左] または [右 ->] に移動",

    -- Decimal settings
    CBAR_DECIMAL_CHOICE_NAME = "タイマー小数点を有効化",
    CBAR_DECIMAL_CHOICE_TT = "常に = タイマーがアクティブな場合、常に小数点を表示します。\n終了時 = より多くのオプションを有効にします。\n表示しない = 表示しません。",
    CBAR_DECIMAL_THOLD_NAME = "小数点表示のしきい値",
    CBAR_DECIMAL_THOLD_TT = "タイマーの残り時間が選択した秒数を下回ると小数点が表示されます",

    -- Expiry settings
    CBAR_EXPIRE_NAME = "終了時のタイマーの色を変更",
    CBAR_EXPIRE_TT = "持続時間が終了に近づくとタイマーの色が変更されます。",
    CBAR_EXPIRE_THOLD_NAME = "終了時のしきい値",
    CBAR_EXPIRE_THOLD_TT = "設定が有効な場合、タイマーの残り時間が選択した秒数を下回ると色が変更されます",
    CBAR_EXPIRE_COLOR = "終了時のタイマーの色",

    -- Marker settings
    CBAR_MARKER_NAME = "敵マーカーを表示",
    CBAR_MARKER_TT = "現在戦闘中の敵の頭上に赤い矢印を表示します。",
    CBAR_MARKER_SIZE = "敵マーカーのサイズ",

    -- Debug settings
    CBAR_DBG_NAME = "デバッグモード",
    CBAR_DBG_TT = "チャットにスキル更新イベントを表示します（|cFF0000スパム警告！|r）。",

    -- Disclaimer
    CBAR_DISCLAIMER = "すべての功績は |cFFFF00@andy.s|r の素晴らしい仕事とコミュニティへの献身に帰属します。\n最初は個人的なニーズに合わせていくつかのカスタマイズ変更を行い、これらの調整を可能にするオプションを追加しただけでした。\nスキルタイマーのトラッキング機能は Solinur と Phinix の仕事にインスパイアされており、私が知っているすべてのことは彼らのコードを読むことから学びました（そしてまだ学ぶべきことがたくさんあります）。",

}

for stringId, stringValue in pairs(strings) do
    SafeAddString(_G[stringId], stringValue, 2)
end
