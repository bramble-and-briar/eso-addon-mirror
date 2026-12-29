AI-assisted development
CZ Encounter Guide 1.2.1   |   CZ 副本攻略助手   |   @CZminus
PC / Mac   ·   Keyboard & Mouse

攻略会持续更新。发现错误、想补充打法或自愿赠送游戏内金币，请在游戏内寄信给 @CZminus（PC 美服）。
Guides are updated regularly. Please mail corrections, additions or voluntary in-game Gold to @CZminus on PC NA.


1.2.1 审核维护 / REVIEW MAINTENANCE
• 强制依赖库最低版本检查；清理原生 ESO API 的多余保护调用及存在检查。只保留三个可选第三方库调用的错误隔离，避免它们影响攻略界面。
• Required dependency minimum-version checks, direct documented native API calls, optional third-party error isolation. All encounter data, indices and settings remain unchanged.
• Credits: AI-assisted development; LibAddonMenu-2.0 (Seerah, sirinsidiator and contributors), LibMainMenu-2.0 (votan and contributors), LibCharacterKnowledge (code65536), Tamriel Trade Centre; thanks to Baertram for ESOUI review feedback.

1.2.0 改动 / CHANGES
• 保留所有旧首领索引、保存数据与图纸/奖励功能；基础攻略以普通老兵（非 HM）打法为主，HM额外变化单独列出。
• 对全部原422条记录逐一复查，另追加10条独立首领/阶段（卢晶结晶护送独立首领、部分试炼小首领和档案馆掠夺者）。
• 短提示使用清楚的触发信号、实际对象及应对步骤，不再仅写“躲圈”等无对象提示。正式中文译名未核实则保留英文专名或说明性中文。
• 修复副本加载和开战事件竞态、迟到Boss名单、换区域与重载、重复拉怪、HUD不可见时计时问题。未匹配时显示实际首领名并引导手动关联；不凭模糊名字猜首领。
• Retains original indices and saved data; reviews all 422 prior records, adds 10 standalone encounters. Veteran non-HM baseline and HM differences are separated; source limitations are documented.
• Fixes encounter-card detection timing, late boss lists, zone/resume states, and HUD visibility countdown. Unmatched boss names produce a clear diagnostic reference rather than guessed tactics.
• Exact live skill names/Chinese localized labels, HM timings, and game client rendering still require live testing; the Archive random pool and all possible optional encounters are not exhaustive.

安装与更新 / INSTALL
1. 退出游戏，备份旧的 CZEncounterGuide 文件夹。解压后以同名文件夹替换旧版，保留 SavedVariables。
   Exit ESO and back up the old folder. Replace the CZEncounterGuide folder. Keep SavedVariables.
   Windows    Documents/Elder Scrolls Online/live/AddOns/CZEncounterGuide/CZEncounterGuide.txt
2. 启用 LibAddonMenu-2.0（AddOnVersion 43 或以上）和 LibMainMenu-2.0（40500 或以上）及其所需依赖。
   Enable LibAddonMenu-2.0 (AddOnVersion 43+) and LibMainMenu-2.0 (40500+) with their dependencies.
3. 重新进入游戏，用 /czguides 打开目录。已登录且客户端已识别插件时可用 /reloadui。
   Start ESO and enter /czguides. Use /reloadui if the client already sees the addon.

界面 / READING THE GUIDE
• 顶部菜单打开攻略。左栏按副本、首领名称或常见缩写搜索，例如 vLC、vCR+3。
  选中活动后展开首领。右栏独立滚动，分机制、奖励、图纸、笔记。图纸列表按可读到的均价降序。
• 攻略面板和战斗提示框的透明度分别设置。可关闭活动横幅和示意图。活动横幅来自游戏资源，
  部分活动没有可用图片。示意图用于说明相对位置与分组，不代表实际距离或即时战斗位置。
• 默认随中文客户端使用中文，其他语言使用英文。可在插件设置里切换后重载。
  部分专名保留英文。活动、奖励、物品名称可能跟随客户端语言。
• Search by activity, boss or common abbreviation. Select a boss in the expanded left column.
  Scroll the right side independently. Use Mechanics, Rewards, Styles or Notes.
  Images use the installed client's activity textures when available. Position diagrams are schematic.
  The guide opacity and card opacity are independent. Change language in settings and reload.

命令 / COMMANDS
/czguides             Open all guides / 打开攻略目录
/czguide              Open current activity. If outside, print a message / 当前副本攻略
/czguide replay       Replay last card / 重播上次攻略
/czguide boss         Print zone ID, boss slot, display name and maximum HP / 识别诊断
/czguide map 2 1      Match guide entry #2 to live boss1; numbers are examples / 关联首领
/czguide hm           Mark this encounter HM / 当前战斗切换 HM
/czguide vet          Mark this encounter Veteran non-HM / 当前战斗切换非 HM
/czguide auto         Clear manual mode override / 清除覆盖
/czguide recordvet    Record verified Veteran non-HM boss max HP / 记录非 HM 最大血量
/czguide recordhm     Record verified HM boss max HP / 记录 HM 最大血量
/czwatch ITEM_LINK    Track item in selected guide / 当前选择攻略添加物品
/czguide watch ITEM_LINK   Track item in current activity / 当前副本添加物品


实战 / ENCOUNTER CARDS
• 在可识别的区域进入首领战后显示速记，招式标题与 HM 文字可分别调色。仅显示打法，不监听每次施法。
  开启普通、HM 及未确认三项时，状态不明会同时显示基础打法和带条件的 HM 提示。老兵不等于 HM。
• 没有自动认出首领时，打开“笔记”，选择正确首领并关联。多个目标时用 /czguide boss 查看槽位，
  再用 /czguide map 编号 槽位。以笔记页编号为准。旧版关联编号保留，攻略阅读顺序可以不同。
• HM 可手动切换。也可在已知两种难度下各记录一次最大生命。仅同 API 版本、同首领、两次血量不同且
  精确匹配时才做推断。特殊成就条件、血量变动、同名阶段及加一加二加三可能无法自动判别。
• 显示位置可在设置解锁后拖动，再点击锁定。调整宽度、字号和背景时可预览。
• Automatic cards summarize recognized encounters. They do not detect individual casts.
  Unknown Veteran status shows conditional HM advice only if all applicable filters are enabled.
  Use Notes for local boss aliases. The entry ID in Notes is stable even if the reading order differs.
  Calibrate only on two confirmed, distinct health values in the same API version. Matching them is
  a heuristic. Use manual overrides for special achievement conditions and combined encounters.

图纸与价格 / STYLES AND PRICES
• 常驻样式系列已内置。LibCharacterKnowledge 可解析章节物品，Tamriel Trade Centre 提供本地挂单均价。
  价格表须由 TTC 客户端另行更新并在游戏内重新加载。插件没有直接联网取价或定时下载的功能。
  均价不等于实际成交价。限时面具等用精确链接加入关注，不会默认标成常驻掉落。
• Permanent motif series are included. Install LibCharacterKnowledge to resolve chapters and
  Tamriel Trade Centre for local listing averages. Update TTC's table externally and reload.
  No internet requests or automatic price downloads. Track limited-time drops by item link.

覆盖与验证 / SCOPE
• 61 个地下城（含 3 个限时夜市场景）、15 个试炼、5 个竞技场类活动（含无限档案馆）。
  共 432 条首领、关卡、支线与阶段记录（原422条全部修订，新10条），124 条含挑战说明，基础机制930条、HM机制151条。保留原有示意图和挑战摘要。
  许多小首领是简明打法，未逐一收录无限档案馆随机池。两种单人变体有独立词缀说明，未单独计数。
  夜市活动可手动搜索，限时开放状态与中文区域匹配以客户端为准。部分额外收藏和成就可能匹配不到。
• 81 activities, 432 boss, stage and side-encounter records (422 revised, 10 added), 124 with HM notes,
  930 base mechanic rows and 151 HM mechanic rows. Existing diagrams and achievement summaries retained. Minor encounters vary in depth. The Infinite Archive pool is not
  exhaustive. Solo variants have modifier notes. Night Market entries are searchable even when closed.
• 详见 Sources.txt 的逐副本资料及核验范围，正式技能名与描述性标题区分；无法核实的 HM 差异和具体数据明确标注。离线模拟覆盖432条中英文攻略、四种提示状态。
  未在 ESO 实机验证所有机制、界面渲染、中文名称、自动识别、收藏跳转或第三方价格库。
  Sources.txt lists references. Offline Lua tests exercise bilingual logic and card modes.
  Rendering, mappings, live mechanics, collection links and third-party pricing need client testing.
  The in-game notice refers to future package releases. There is no background updater.

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.
