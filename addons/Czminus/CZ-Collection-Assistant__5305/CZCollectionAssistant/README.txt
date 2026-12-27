CZ Collection Assistant / CZ 智能图鉴助手
Version 1.1.0 | Author: @CZminus

SUPPORT & FEEDBACK / 赞助与反馈
If you enjoy this addon, voluntary in-game gold donations, suggestions and bug reports are welcome.
Please send in-game mail to @CZminus (PC/NA).
This addon is free; donations do not unlock additional features.
欢迎自愿赠送游戏内金币，或提出建议、反馈问题。请在游戏内发送邮件至 @CZminus（PC/NA）。
本插件完全免费，赞助不会解锁额外功能。

INSTALL / 安装
Extract the CZCollectionAssistant folder directly into Documents/Elder Scrolls Online/live/AddOns.
Install and enable LibAddonMenu-2.0. Replace any older CZCollectionAssistant folder (keep SavedVariables).
If upgrading from the old RX-named version, exit ESO first. Move RXCollectionAssistant out of AddOns.
To preserve old preferences, copy SavedVariables/RXCollectionAssistant.lua to CZCollectionAssistant.lua
only if the new file does not exist. Keep the original backup.
将 CZCollectionAssistant 文件夹直接放入 live/AddOns，安装并启用 LibAddonMenu-2.0。
覆盖旧 CZ 版时保留 SavedVariables。若从 RX 版升级，先退出游戏并移出 RX 插件文件夹。
若 CZ 的设置文件还不存在，可复制 RXCollectionAssistant.lua 设置文件并重命名为
CZCollectionAssistant.lua（在 SavedVariables 文件夹中）。请保留原文件。

LANGUAGE / 语言
Settings > Addons > CZ Collection Assistant > Language / 语言.
Auto follows the game client: Chinese for Chinese, English otherwise.
Select Chinese or English to override the automatic choice. Use the offered Reload UI button.
设置顶部可选择跟随游戏、中文或 English，界面重载后生效。两个 CZ 插件独立保存语言偏好。
Only addon interface text changes; item names and game text follow the game client.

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
/czbind preview     Preview candidates; no actions
/czbind use         Manually use one matching item
/czbind stop        Pause automatic processing and clear queue

NPC dialogue is not part of this addon. CZ NPC Subtitles is a separate optional addon.
Independently developed; not created by, affiliated with, or endorsed by ZeniMax or its affiliates.
