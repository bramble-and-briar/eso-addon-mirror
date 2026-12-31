-- Words follow the game's Japanese client: 手掛かり, 占う, 発掘, 期限切れ, ゾーン.
-- As there, a half-width ":" and a space separate a label from its value.
-- Nouns have no plural, so most plural choices are left out.

ZO_CreateStringId("SI_ACUR_TITLE", "Antiquity Curator")
ZO_CreateStringId("SI_BINDING_NAME_ACUR_TOGGLE", "手掛かりリストを開く")

-- Window
ZO_CreateStringId("SI_ACUR_SEARCH_DEFAULT", "名前、ゾーン、報酬で検索")
ZO_CreateStringId("SI_ACUR_HINT", "クリック: マップで追跡  -  右クリック: メニュー")
ZO_CreateStringId("SI_ACUR_EMPTY", "フィルターに一致する手掛かりがありません。")
ZO_CreateStringId("SI_ACUR_SUMMARY", "手掛かり<<1>>件  ·  <<4>>日以内に<<2>>件  ·  <<5>>日以内にさらに<<3>>件")
ZO_CreateStringId("SI_ACUR_SUMMARY_HIDDEN", "<<1>>件非表示")

-- Columns. The other headers are the game's own strings (UI.xml).
ZO_CreateStringId("SI_ACUR_COL_EXPIRES", "期限")
ZO_CreateStringId("SI_ACUR_COL_DONE", "発掘")

-- Cells
ZO_CreateStringId("SI_ACUR_EXPIRED", "期限切れ")
ZO_CreateStringId("SI_ACUR_NO_EXPIRY", "無期限")
ZO_CreateStringId("SI_ACUR_CODEX_PROGRESS", "<<1>>/<<2>>")
ZO_CreateStringId("SI_ACUR_FRAGMENT_OF", "<<3>> <<1>>/<<2>>")

-- Reward
ZO_CreateStringId("SI_ACUR_REWARD_LIST", "複数のうち1つ")

-- Filters
ZO_CreateStringId("SI_ACUR_FILTER_ZONE", "このゾーンで占い可能")
ZO_CreateStringId("SI_ACUR_FILTER_EXPIRING", "期限切れ間近")
ZO_CreateStringId("SI_ACUR_FILTER_NEVER", "未発掘")
ZO_CreateStringId("SI_ACUR_HIDE_SKILL_LOW", "スキル不足の手掛かりを非表示")

-- Tooltip
ZO_CreateStringId("SI_ACUR_TT_SET", "古遺物セットの破片: <<1>> (<<2>>/<<3>> 発見済み)")
ZO_CreateStringId("SI_ACUR_TT_REWARD", "報酬: <<1>>")
ZO_CreateStringId("SI_ACUR_TT_PROGRESS", "占いの進行状況: <<1>>/<<2>>")
ZO_CreateStringId("SI_ACUR_TT_SKILL_LOW", "(スキルレベル不足)")
ZO_CreateStringId("SI_ACUR_TT_RECOVERED", "発掘回数: <<1>>")

-- Row menu
ZO_CreateStringId("SI_ACUR_MENU_TRACK", "追跡してマップに表示")

-- Chat
ZO_CreateStringId("SI_ACUR_CHAT_EXPIRING", "<<1>> (<<2>>): 残り<<3>>")
ZO_CreateStringId("SI_ACUR_CHAT_NO_JOURNAL", "日記にタブを追加できなかったため、フローティングウィンドウを使用します (<<1>>)")
ZO_CreateStringId("SI_ACUR_CHAT_NONE_EXPIRING", "<<1>>日以内に期限切れになる手掛かりはありません。")

-- Help: what each /curator command does, shown after its name.
ZO_CreateStringId("SI_ACUR_HELP_OPEN", "手掛かりリストを開く (日記のタブまたはウィンドウ)")
ZO_CreateStringId("SI_ACUR_HELP_WINDOW", "フローティングウィンドウを開く/閉じる")
ZO_CreateStringId("SI_ACUR_HELP_EXPIRING", "期限切れ間近の手掛かりをチャットに表示")
ZO_CreateStringId("SI_ACUR_HELP_SETTINGS", "設定を開く")

-- Reminders. The band words come in coloured as <<2>> (or <<3>>).
ZO_CreateStringId("SI_ACUR_BAND_VERY_SOON", "まもなく")
ZO_CreateStringId("SI_ACUR_BAND_SOON", "近いうちに")
ZO_CreateStringId("SI_ACUR_REMIND_LOGIN", "<<1>>。/curatorと入力すると手掛かりを確認できます。")
ZO_CreateStringId("SI_ACUR_REMIND_LOGIN_CLAUSE", "<<2>>期限切れになる手掛かり<<1>>件")
ZO_CreateStringId("SI_ACUR_REMIND_SHORT_CLAUSE", "<<2>><<1>>件")
-- <<1>> the counts, <<2>> how many leads they add up to, <<3>> the time left on the first to expire.
ZO_CreateStringId("SI_ACUR_REMIND_EARLIEST", "<<1>> (<<2[残り/最短で残り]>><<3>>)")
ZO_CreateStringId("SI_ACUR_REMIND_ZONE", "<<1>>: 手掛かり<<2>>件")
ZO_CreateStringId("SI_ACUR_REMIND_ZONE_CLAUSE", "<<2>>期限切れ<<1>>件")
ZO_CreateStringId("SI_ACUR_WARN_ONE", "<<1>>は<<2>>期限切れになります")
ZO_CreateStringId("SI_ACUR_WARN_COUNT", "手掛かり<<1>>件が<<2>>期限切れになります")
ZO_CreateStringId("SI_ACUR_WARN_ZONE_ONE", "<<1>>: <<2>>は<<3>>期限切れになります")
ZO_CreateStringId("SI_ACUR_WARN_ZONE_COUNT", "<<1>>: 手掛かり<<2>>件が<<3>>期限切れになります")

-- Settings
ZO_CreateStringId("SI_ACUR_SET_EXPIRY", "期限")
ZO_CreateStringId("SI_ACUR_SET_URGENT", "「まもなく」とみなす残り日数")
ZO_CreateStringId("SI_ACUR_SET_URGENT_TT", "残り時間がこれより短い手掛かりは赤で表示され、通知では「まもなく」期限切れになると表示されます。")
ZO_CreateStringId("SI_ACUR_SET_SOON", "「近いうちに」とみなす残り日数")
ZO_CreateStringId("SI_ACUR_SET_SOON_TT", "残り時間がこれより短い手掛かりは黄色で表示され、フィルター「期限切れ間近」に含まれます。通知では「近いうちに」期限切れになると表示されます。")
ZO_CreateStringId("SI_ACUR_SET_REMINDERS", "通知")
ZO_CreateStringId("SI_ACUR_SET_REMIND_LOGIN", "ログイン時のチャットメッセージ")
ZO_CreateStringId("SI_ACUR_SET_REMIND_LOGIN_TT", "ログイン時に、まもなく、または近いうちに期限切れになる手掛かりの数をチャットに表示します。/reloaduiの後には再表示されません。")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE", "ゾーン到着時のチャットメッセージ")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE_TT", "手掛かりを持っているゾーンにセッション中初めて到着した時、その数をチャットに表示します。どのゾーンでも占える手掛かりは含まれません。")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE_ONLY", "期限切れ間近の手掛かりがある時のみ")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE_ONLY_TT", "ゾーンの手掛かりのうち、まもなく、または近いうちに期限切れになるものが1つもない場合、ゾーンのメッセージを表示しません。")
ZO_CreateStringId("SI_ACUR_SET_REMIND_CENTER", "画面中央に警告を表示")
ZO_CreateStringId("SI_ACUR_SET_REMIND_CENTER_TT", "ログイン時と、セッション中初めてゾーンに到着した時、まもなく期限切れになる手掛かりがあれば画面中央に警告を表示します。")
ZO_CreateStringId("SI_ACUR_SET_WINDOW", "ウィンドウ")
ZO_CreateStringId("SI_ACUR_SET_USE_JOURNAL", "日記で開く")
ZO_CreateStringId("SI_ACUR_SET_USE_JOURNAL_TT", "/curatorと割り当てたキーで、日記のAntiquity Curatorタブを開きます。オフの場合、またはゲームパッドモードでは、フローティングウィンドウを開きます。")
ZO_CreateStringId("SI_ACUR_SET_LOCK", "ウィンドウの位置を固定")
