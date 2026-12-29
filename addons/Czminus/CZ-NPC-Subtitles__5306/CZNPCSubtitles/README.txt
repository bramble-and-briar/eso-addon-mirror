CZ NPC Subtitles / CZ NPC字幕助手
Version 1.2.2 | Author: @CZminus
AI-assisted development: AI generated and assisted with code, localization and review.
Credits: LibAddonMenu-2.0 by Seerah and sirinsidiator, with contributors.
https://www.esoui.com/downloads/info7.html
Thanks to Baertram for the ESOUI review.
ESO UI API reference: https://github.com/esoui/esoui

SUPPORT & FEEDBACK / 赞助与反馈
If you enjoy this addon, voluntary in-game gold donations, suggestions and bug reports are welcome.
Please send in-game mail to @CZminus (PC/NA).
This addon is free; donations do not unlock additional features.
欢迎自愿赠送游戏内金币，或提出建议、反馈问题。请在游戏内发送邮件至 @CZminus（PC/NA）。
本插件完全免费，赞助不会解锁额外功能。

INSTALL / 安装
Extract the CZNPCSubtitles folder directly into Documents/Elder Scrolls Online/live/AddOns.
Install LibAddonMenu-2.0 r43 or newer to access the optional settings panel. Subtitle display and slash commands work without the library. Replace any older CZNPCSubtitles folder (keep SavedVariables).
If upgrading from the old RX-named version, exit ESO first. Move RXNPCSubtitles out of AddOns.
To preserve old preferences, copy SavedVariables/RXNPCSubtitles.lua to CZNPCSubtitles.lua
only if the new file does not exist. Keep the original backup.
将 CZNPCSubtitles 文件夹直接放入 live/AddOns，安装 LibAddonMenu-2.0 r43 或更新版后可使用设置面板；字幕及指令无需依赖库。
覆盖旧 CZ 版时保留 SavedVariables。若从 RX 版升级，先退出游戏并移出 RX 插件文件夹。
若 CZ 的设置文件还不存在，可复制 RXNPCSubtitles.lua 设置文件并重命名为
CZNPCSubtitles.lua（在 SavedVariables 文件夹中）。请保留原文件。

LANGUAGE / 语言
Settings > Addons > CZ NPC Subtitles > Language / 语言.
Auto follows the game client: Chinese for Chinese, English otherwise.
Select Chinese or English to override the automatic choice. Use the offered Reload UI button.
设置顶部可选择跟随游戏、中文或 English，界面重载后生效。两个 CZ 插件独立保存语言偏好。
This is an interface localization feature, not a dialogue translation engine.
Actual NPC dialogue is whatever text the game provides. NPC 对话原文不会被插件翻译。

FEATURES / 功能
- Fixed-screen subtitles, above-crosshair bubbles, and experimental smart overhead positioning.
- Filters for ordinary NPC dialogue, identifiable companions and bosses, emotes and interactive dialogue.
- Native chat and subtitle event deduplication; no ordinary player chat copying.
- Draggable position editor with save/lock, horizontal and vertical center controls.
- Adaptive width, text wrapping, pagination, separate custom text/name colors, and timing options.
- On/off switch, preview and positioning statistics.
- Overhead positioning depends on coordinates exposed by the ESO API; it is not guaranteed for every NPC. Unsupported camera rendering falls back to the configured reticle/fixed-screen mode.
- Native game subtitles and chat settings remain unchanged.

COMMANDS / 指令
/cznpc             Settings
/cznpc toggle      Enable or disable
/cznpc move        Move fixed subtitle
/cznpc lock        Save position
/cznpc center      Center both axes
/cznpc centerx     Center horizontally
/cznpc centery     Center vertically
/cznpc preview     Preview
/cznpc smart       Experimental positioning
/cznpc reticle     Crosshair positioning
/cznpc screen      Fixed-screen positioning
/cznpc status      Show statistics

Independently developed; not created by, affiliated with, or endorsed by ZeniMax or its affiliates.

ZOS REQUIRED COPYRIGHT DISCLOSURE
This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.
