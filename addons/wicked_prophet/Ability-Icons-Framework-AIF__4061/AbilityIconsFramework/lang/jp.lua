local strings = {
    -- Settings Menu
    SI_AIF_PANEL_NAME             = "Ability Icons Framework",
    SI_AIF_PANEL_DESC             = "アビリティアイコンと戦闘UIをカスタマイズするためのフレームワーク。",
    SI_AIF_SETTINGS_HEADER        = "設定",
    SI_AIF_GLOBAL_SETTINGS        = "すべてのキャラクターで同じ設定を使用する",
    SI_AIF_GLOBAL_SETTINGS_WARN   = "切り替えると、現在の書記・基本アイコン・解像度の設定が切り替え先のプロファイルにコピーされます。",
    SI_AIF_SCRIBING_ICONS         = "カスタム書記アイコンを使用する",
    SI_AIF_BASE_GAME_ICONS        = "基本ゲームのアイコンを置き換える",
    SI_AIF_RESOLUTION             = "基本ゲームアイコンの解像度",
    SI_AIF_RESOLUTION_TIP         = "デフォルトゲームアイコンに使用するテクスチャ解像度",
    SI_AIF_RESOLUTION_WARN        = "変更を適用するには /reloadui が必要です",
    SI_AIF_RELOAD_UI              = "UIを再読み込み",
    SI_AIF_PACK_ORDER_SUBMENU     = "アイコンパックの読み込み順",
    SI_AIF_PACK_PRIORITY          = "アイコンパックの優先度",

    -- Slash Commands & Chat
    SI_AIF_COMMANDS_HEADER        = "使用可能なコマンド:",
    SI_AIF_COMMAND_DETAILS        = "  /aif details <スロット 3-8> [裏バーは 1]",
    SI_AIF_COMMAND_ICONS          = "  /aif icons <スロット 3-8> [裏バーは 1]",
    SI_AIF_COMMAND_VARS           = "  /aif vars (保存された変数を確認)",
    SI_AIF_COMMAND_SETTINGS       = "  /aifgb (設定メニューを開く)",
    SI_AIF_SLOT_EMPTY             = "スロット <<1>> (バー <<2>>) は空です。",
    SI_AIF_SLOT_REDIRECT_NONE     = "  リダイレクト先: (なし)",
}

for stringId, stringValue in pairs(strings) do
    SafeAddString(_G[stringId], stringValue, 1)
end
