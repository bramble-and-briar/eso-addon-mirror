-- Words follow the game's Simplified Chinese client: 线索, 探知, 发掘, 过期, 区域.
-- As there, punctuation is full-width: ：（）“”。
-- Nouns have no plural, so most plural choices are left out.

ZO_CreateStringId("SI_ACUR_TITLE", "Antiquity Curator")
ZO_CreateStringId("SI_BINDING_NAME_ACUR_TOGGLE", "打开线索列表")

-- Window
ZO_CreateStringId("SI_ACUR_SEARCH_DEFAULT", "搜索名称、区域或奖励")
ZO_CreateStringId("SI_ACUR_HINT", "点击：在地图上追踪  -  右键点击：菜单")
ZO_CreateStringId("SI_ACUR_EMPTY", "没有符合筛选条件的线索。")
ZO_CreateStringId("SI_ACUR_SUMMARY", "<<1>>条线索  ·  <<4>>天内过期：<<2>>条  ·  <<5>>天内过期：另有<<3>>条")
ZO_CreateStringId("SI_ACUR_SUMMARY_HIDDEN", "已隐藏<<1>>条")

-- Columns. The other headers are the game's own strings (UI.xml).
ZO_CreateStringId("SI_ACUR_COL_EXPIRES", "剩余时间")
ZO_CreateStringId("SI_ACUR_COL_DONE", "发掘")

-- Cells
ZO_CreateStringId("SI_ACUR_EXPIRED", "已过期")
ZO_CreateStringId("SI_ACUR_NO_EXPIRY", "无期限")
ZO_CreateStringId("SI_ACUR_CODEX_PROGRESS", "<<1>>/<<2>>")
ZO_CreateStringId("SI_ACUR_FRAGMENT_OF", "<<3>> <<1>>/<<2>>")

-- Reward
ZO_CreateStringId("SI_ACUR_REWARD_LIST", "多种奖励之一")

-- Filters
ZO_CreateStringId("SI_ACUR_FILTER_ZONE", "可在此区域探知")
ZO_CreateStringId("SI_ACUR_FILTER_EXPIRING", "即将过期")
ZO_CreateStringId("SI_ACUR_FILTER_NEVER", "从未发掘")
ZO_CreateStringId("SI_ACUR_HIDE_SKILL_LOW", "隐藏技能等级不足的线索")

-- Tooltip
ZO_CreateStringId("SI_ACUR_TT_SET", "古物套装碎片：<<1>>（已找到<<2>>/<<3>>）")
ZO_CreateStringId("SI_ACUR_TT_REWARD", "奖励：<<1>>")
ZO_CreateStringId("SI_ACUR_TT_PROGRESS", "探知进度：<<1>>/<<2>>")
ZO_CreateStringId("SI_ACUR_TT_SKILL_LOW", "（技能等级不足）")
ZO_CreateStringId("SI_ACUR_TT_RECOVERED", "已发掘<<1>>次")

-- Row menu
ZO_CreateStringId("SI_ACUR_MENU_TRACK", "追踪并展示于地图中")

-- Chat
ZO_CreateStringId("SI_ACUR_CHAT_EXPIRING", "<<1>>（<<2>>）：剩余<<3>>")
ZO_CreateStringId("SI_ACUR_CHAT_NO_JOURNAL", "无法在日志中添加标签页，将使用浮动窗口（<<1>>）")
ZO_CreateStringId("SI_ACUR_CHAT_NONE_EXPIRING", "<<1>>天内没有线索过期。")

-- Help: what each /curator command does, shown after its name.
ZO_CreateStringId("SI_ACUR_HELP_OPEN", "打开线索列表（日志标签页或窗口）")
ZO_CreateStringId("SI_ACUR_HELP_WINDOW", "打开或关闭浮动窗口")
ZO_CreateStringId("SI_ACUR_HELP_EXPIRING", "在聊天中列出即将过期的线索")
ZO_CreateStringId("SI_ACUR_HELP_SETTINGS", "打开设置")

-- Reminders. The band words come in coloured as <<2>> (or <<3>>).
ZO_CreateStringId("SI_ACUR_BAND_VERY_SOON", "马上")
ZO_CreateStringId("SI_ACUR_BAND_SOON", "即将")
ZO_CreateStringId("SI_ACUR_REMIND_LOGIN", "<<1>>。输入 /curator 查看你的线索。")
ZO_CreateStringId("SI_ACUR_REMIND_LOGIN_CLAUSE", "<<1>>条线索<<2>>过期")
ZO_CreateStringId("SI_ACUR_REMIND_SHORT_CLAUSE", "<<1>>条<<2>>过期")
-- <<1>> the counts, <<2>> how many leads they add up to, <<3>> the time left on the first to expire.
ZO_CreateStringId("SI_ACUR_REMIND_EARLIEST", "<<1>>（<<2[剩余/最早一条剩余]>><<3>>）")
ZO_CreateStringId("SI_ACUR_REMIND_ZONE", "<<1>>：<<2>>条线索")
ZO_CreateStringId("SI_ACUR_REMIND_ZONE_CLAUSE", "<<1>>条<<2>>过期")
ZO_CreateStringId("SI_ACUR_WARN_ONE", "“<<1>>”<<2>>过期")
ZO_CreateStringId("SI_ACUR_WARN_COUNT", "<<1>>条线索<<2>>过期")
ZO_CreateStringId("SI_ACUR_WARN_ZONE_ONE", "<<1>>：“<<2>>”<<3>>过期")
ZO_CreateStringId("SI_ACUR_WARN_ZONE_COUNT", "<<1>>：<<2>>条线索<<3>>过期")

-- Settings
ZO_CreateStringId("SI_ACUR_SET_EXPIRY", "过期时间")
ZO_CreateStringId("SI_ACUR_SET_URGENT", "“马上过期”：少于（天）")
ZO_CreateStringId("SI_ACUR_SET_URGENT_TT", "剩余时间少于此值的线索以红色显示，提醒中会说明它们马上过期。")
ZO_CreateStringId("SI_ACUR_SET_SOON", "“即将过期”：少于（天）")
ZO_CreateStringId("SI_ACUR_SET_SOON_TT", "剩余时间少于此值的线索以黄色显示，并出现在“即将过期”筛选中，提醒中会说明它们即将过期。")
ZO_CreateStringId("SI_ACUR_SET_REMINDERS", "提醒")
ZO_CreateStringId("SI_ACUR_SET_REMIND_LOGIN", "登录时的聊天消息")
ZO_CreateStringId("SI_ACUR_SET_REMIND_LOGIN_TT", "登录时，用一条聊天消息显示马上过期和即将过期的线索数量。使用 /reloadui 后不会重复显示。")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE", "进入区域时的聊天消息")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE_TT", "每次登录后首次进入你拥有线索的区域时，用一条聊天消息显示线索数量。可在任意区域探知的线索不计入。")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE_ONLY", "仅限有线索即将过期的区域")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE_ONLY_TT", "除非该区域至少有一条线索马上过期或即将过期，否则不显示区域消息。")
ZO_CreateStringId("SI_ACUR_SET_REMIND_CENTER", "屏幕中央警告")
ZO_CreateStringId("SI_ACUR_SET_REMIND_CENTER_TT", "登录时，以及每次登录后首次进入某个区域时，如果有线索马上过期，则在屏幕中央显示警告。")
ZO_CreateStringId("SI_ACUR_SET_WINDOW", "窗口")
ZO_CreateStringId("SI_ACUR_SET_USE_JOURNAL", "在日志中打开")
ZO_CreateStringId("SI_ACUR_SET_USE_JOURNAL_TT", "/curator 和快捷键会打开日志中的 Antiquity Curator 标签页。关闭此选项或使用手柄模式时，则会打开浮动窗口。")
ZO_CreateStringId("SI_ACUR_SET_LOCK", "锁定窗口位置")
