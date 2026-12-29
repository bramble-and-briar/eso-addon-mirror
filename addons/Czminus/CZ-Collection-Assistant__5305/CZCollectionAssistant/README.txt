CZ Collection Assistant / CZ 智能图鉴助手
Version 1.2.4 | Author: @CZminus

AI DISCLOSURE & CREDITS / AI 使用声明与致谢
AI-assisted code development. Thanks to Seerah, sirinsidiator and the contributors
to LibAddonMenu-2.0 (https://www.esoui.com/downloads/info7-LibAddonMenu.html).
ESO UI/API belongs to ZeniMax. ESOUI review guidance by Baertram:
https://www.esoui.com/forums/showthread.php?t=10790
本插件使用 AI 辅助编程。感谢 LibAddonMenu-2.0 的作者及贡献者，以及 ESOUI 审核建议。

VERSION 1.2.4 / 更新说明
- Added the complete ZOS-required copyright and trademark disclosure; no functionality changed.
- 补齐 ZOS 官方版权声明，现有功能保持不变。

VERSION 1.2.3 / 更新说明
- All existing binding, learning, link filters and nine categorized shortcuts are preserved.
- Manifest requires LibAddonMenu-2.0 AddOnVersion 43 or newer.
- Native BAG_BACKPACK event filter skips other bags before Lua runs; normal and
  non-new backpack updates remain available to track stacks and slot moves.
- Removed redundant checks on documented API globals and the GetCVar/StartChatInput
  protected Lua wrappers; validate the actual unsent draft before changing pages.
- Retained exception containment only around actual game item actions. A refused or
  errored action is skipped without bypassing or retrying the game restriction.
- 保留原有全部功能与设置，增加事件原生背包筛选，修复必须依赖版本要求，清理多余 API 判断。
  实际物品操作保留异常保护，不绕过游戏限制；一键链接仍只填草稿，不自动发送。

SUPPORT & FEEDBACK / 赞助与反馈
If you enjoy this addon, voluntary in-game gold donations, suggestions and bug reports are welcome.
Please send in-game mail to @CZminus (PC/NA).
This addon is free; donations do not unlock additional features.
欢迎自愿赠送游戏内金币，或提出建议、反馈问题。请在游戏内发送邮件至 @CZminus（PC/NA）。
本插件完全免费，赞助不会解锁额外功能。

INSTALL / 安装
Extract the CZCollectionAssistant folder directly into Documents/Elder Scrolls Online/live/AddOns.
Install and enable LibAddonMenu-2.0 (r43 or newer, required). Replace any older CZCollectionAssistant folder (keep SavedVariables).
If upgrading from the old RX-named version, exit ESO first. Move RXCollectionAssistant out of AddOns.
To preserve old preferences, copy SavedVariables/RXCollectionAssistant.lua to CZCollectionAssistant.lua
only if the new file does not exist. Keep the original backup.
将 CZCollectionAssistant 文件夹直接放入 live/AddOns，安装并启用 LibAddonMenu-2.0（r43 或更新版本，必需）。
覆盖旧 CZ 版时保留 SavedVariables。若从 RX 版升级，先退出游戏并移出 RX 插件文件夹。
若 CZ 的设置文件还不存在，可复制 RXCollectionAssistant.lua 设置文件并重命名为
CZCollectionAssistant.lua（在 SavedVariables 文件夹中）。请保留原文件。

LANGUAGE / 语言
Settings > Addons > CZ Collection Assistant > Language / 语言.
Auto follows the game client: Chinese for Chinese, English otherwise.
Select Chinese or English to override the automatic choice. Use the offered Reload UI button.
设置顶部可选择跟随游戏、中文或 English，界面重载后生效。两个 CZ 插件独立保存语言偏好。
Only addon interface text changes; item names and game text follow the game client.

CHAT NOTIFICATIONS / 聊天框提示
Open /czbind and look just below the language selector. Enable chat notifications is on by default.
Turn it off to silence all add-on chat messages, including errors, previews, pause and command feedback.
Show successful actions retains your earlier preference. These controls leave the binding dialog and queue intact.
输入 /czbind，在语言选项下方找到“聊天框提示”。关闭“启用聊天框提示”可立即静音本插件的
全部聊天消息，包括错误、预览、暂停与命令反馈。“显示处理成功的消息”沿用旧设置。
开关不会清空队列或影响绑定确认框。

LINK ITEMS / 一键链接
Open /czbind > Link Items Settings. New acquisitions are tracked locally per character, even
when automatic processing is disabled. Default order is newest to oldest. Existing items
from before installation have unknown dates and are ordered behind new recorded acquisitions
(by backpack slot within that unknown group). A stack is one link; additional stack arrivals
can update its recency. Moving a known item between slots does not make it newly acquired.
By default, pagination and unlimited item count are enabled. Turn off unlimited to set a
1–250 item cap (initial value 3). The game's chat character cap always applies.
When pagination is enabled, send or clear the draft and click Next to continue that batch.
Turn pagination off to always start from the latest matching items. Shift-click or /czbind relink
starts over; changing link settings resets the page. New arrivals join the next fresh scan.
Only tradable backpack items are eligible; temporary group-tradable sets are identified by
the game's trade window, not by a historical dungeon-source field. Permanently bound,
locked and stolen items are excluded. Companion gear is a separate category. Quality and
no-trait options apply to gear only; plans, crafting motifs, outfit style pages, and food/drink
recipes have separate switches. Each eligible copy/stack gets one link, never auto-sent.
Choose a chat channel first, then inspect the draft and press Enter yourself.
All link settings are independent of binding/learning; linking never changes items.

输入 /czbind > 一键链接设置。即使关闭自动处理，也会按角色记录进入背包的新物品顺序，
默认最新到最旧。安装前的旧物品无法恢复真实日期，排在新记录之后，同组按背包格稳定排序。
堆叠物品每堆一个链接，新增数量可更新该堆顺序；移动已记录物品不会刷新获取顺序。
默认开启翻页和不限制单次数量。关闭“不设单次物品数量上限”后，可设置 1–250 件（初始 3 件）。
游戏聊天框长度限制始终有效。开启翻页：发送/清空草稿后点下一批，链接剩余物品；
关闭翻页：每次重新扫描，并从同一顺序的第一批开始。Shift 点击或 /czbind relink 可重新开始。
修改链接设置会重置翻页；新掉落进入下一次重新扫描的候选。
只包含背包中可交易物品。副本/团队套装按限时队友交易资格判断，并非根据历史掉落来源。
排除永久绑定、锁定及赃物。伙伴装备独立分类；品质和无特性筛选仅影响装备。
家具图纸、制作样式图纸、外观样式书页、食谱和饮品配方独立筛选。
链接只填入当前聊天框，不自动发送、不改变物品，也不会影响原有自动绑定与学习。

CATEGORY LINK BUTTONS / 分类一键链接按钮
In /czbind > Category Link Buttons, enable the secondary master switch (OFF by default).
The original Link Items button remains. Individual switches show or hide Gear (player gear),
Motifs, Outfit Style Pages, Recipes, Furnishing Plans, Companion Gear, Dungeon/Trial Sets,
Other Sets and Non-set Gear. The first six are selected by default, the three more granular
gear categories are optional. All switches control visibility only. Every shortcut applies
the existing link filters, order, per-batch limit, and independent pagination; Shift-click resets
only that shortcut's page. Changing shared filter/order/limit settings resets all pages.
The inventory's existing button position also controls these shortcuts; hidden buttons use
no layout space. The main Link Items visibility switch hides the entire link button group.

输入 /czbind > 分类一键链接按钮，开启次级总开关（默认关闭）。原“一键链接”保留。
装备（玩家装备）、制作样式图纸、外观样式页、食谱、家具图纸、伙伴装备，以及更细分的
副本/团队套装、其他套装、非套装各有独立显示开关。前六类默认勾选，后三类默认关闭。
各按钮仅显示/隐藏，沿用原有筛选、排序、数量上限；各自独立翻页，Shift 点击仅重置该按钮。
更改共用筛选、排序、数量设置会重新开始所有分页。按钮跟随原背包按钮的位置设置，
隐藏项不会占空间；关闭原“一键链接”显示开关会同时隐藏所有分类链接按钮。

FEATURES / 功能
- Automatically bind uncollected item set gear, optionally collected pieces and companion gear.
- Optional protection for group-tradable loot; skip locked, stolen, junk and permanently bound items.
- Learn unknown crafting motifs, outfit pages, furnishing plans and furnishing collectibles when verified.
- Open supported unopened treasure map and master writ containers; optional sealed writ quest prompt.
- Optional inventory Bind All button, confirmation, preview, manual single-item use and master switch.
- Automatic processing is OFF on a fresh install. Binding and learning are irreversible.
- The game may reject protected actions. The addon skips a rejected action and never bypasses restrictions.
- No automatic quest acceptance, crafting, treasure digging, equipping, selling or destruction.
- Both the legacy settings and the existing item-ID allowlists are preserved in this update.

COMMANDS / 指令
/czbind             Settings
/czbind bind        Bind matching gear
/czbind link        Insert links according to settings / 按设置链接
/czbind relink      Rescan and start over / 从头扫描
/czbind preview     Preview candidates; no actions
/czbind use         Manually use one matching item
/czbind stop        Pause automatic processing and clear queue

NPC dialogue is not part of this addon. CZ NPC Subtitles is a separate optional addon.
Independently developed; not created by, affiliated with, or endorsed by ZeniMax or its affiliates.

ZOS REQUIRED COPYRIGHT DISCLOSURE
This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.
