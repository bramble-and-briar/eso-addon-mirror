CZ COMPANION RAPPORT 1.0.9
CZ 同伴好感度 | @CZminus
============================================================

AI-assisted development: AI was used for visual research, Lua generation and
refinement, original icon and text-asset creation, and automated checks.
See COPYRIGHT.txt for full credits, references, and license notices.

PLATFORM AND DEPENDENCY
PC / Mac — ESO API 101051 (Update 51)
Required: LibAddonMenu-2.0, AddOnVersion 43 or newer (install separately).
https://www.esoui.com/downloads/info7-LibAddonMenu-2.0.html

ABOUT
A small, independent visual add-on inspired by medieval reputation
notifications. Actual ESO companion rapport gains show an ivory notification
and an original gold smiling face; losses show an original crimson face.
The notification appears in the upper-right corner with a smooth fade.
By default, the words are Rapport gained / lost (获得好感 / 失去好感).
The optional Reputation gained / lost wording changes presentation only;
all triggers remain real ESO companion rapport changes.

FEATURES
- English and Simplified Chinese, automatic game-language detection or manual choice.
- Thin original-style font weight by default, or a heavier alternative.
- Size-adaptive antialiased text textures; default size 80%, range 60–160%.
- Configurable right margin, top margin, display time (1.5–8 seconds).
- Optional exact signed rapport change, whenever the underlying exact values are available.
- Independently enabled replacement of the original rapport loot-history message.
  Native rapport is retained when the replacement cannot be accepted. Other
  loot-history entries, experience messages and gameplay are unchanged.
- Up to four visible notifications; a bounded queue handles additional changes.
- Built-in gain/loss previews. No additional dependency besides LibAddonMenu-2.0.

INSTALLATION
1. Install LibAddonMenu-2.0 r43 or newer separately (Minion or ESOUI).
2. Extract this ZIP so the folder CZCompanionRapport, containing the .txt
   manifest, is directly under Documents/Elder Scrolls Online/live/AddOns/.
3. Enable CZ Companion Rapport in the Add-Ons list, then use /reloadui if
   updating while in-game.
4. Open Settings > Add-ons > CZ Companion Rapport or use preview commands.

If previously using the combined CZMedievalNotifications add-on, remove
that old add-on folder to avoid duplicate notifications. CZ Hare Alerts is
a different, optional standalone add-on and is not necessary here.
SavedVariables are kept using the existing CZCompanionRapport_Saved identity.
If migrating preferences from the earlier combined add-on, exit ESO first and
back up both SavedVariables files before copying CZMedievalNotifications.lua
to CZCompanionRapport.lua. Fresh users do not need to do this.

COMMANDS
/czrapport       Preview both notifications
/czrapport gain  Preview gain
/czrapport loss  Preview loss
/czrapport off   Disable the custom notification
/czrapport on    Enable the custom notification
/czrapport status  Local diagnostic counters and current companion rapport

COMPATIBILITY AND PRIVACY
The add-on receives EVENT_COMPANION_RAPPORT_UPDATE, the corresponding
shared native loot-history callback, and a low-frequency public active
rapport-value observation as a fallback. It deduplicates matching changes,
resets the fallback baseline on companion or player activation, and changes
only notification presentation. It does not generate rapport or modify
companions, quests, combat, inventory, or player actions. The optional
native suppression is conditional on successful custom acceptance;
if another add-on replaces that exact notification, disable duplicate
replacement in one add-on. Only user preferences are saved locally through
ESO's SavedVariables. All textures are original DDS assets; no executable,
external service, network request, advertising, or paid feature is included.

COPYRIGHT AND DISCLAIMER
This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.

Independent free, non-commercial fan project. Visual inspiration:
Kingdom Come: Deliverance II by Warhorse Studios. All trademarks and
third-party intellectual property belong to their respective rights holders.
No affiliation or endorsement is claimed, and no proprietary game assets
or fonts from Kingdom Come: Deliverance II are distributed.
Original AI-assisted artwork, Alegreya and Noto Serif CJK SC rasterized
lettering; full attributions and license notices are included in COPYRIGHT.txt
and LICENSES/.

简体中文
============================================================
CZ 同伴好感度是一款独立、免费、非商业的界面美化插件。
灵感来自《天国：拯救 II》的中世纪声望提示风格，但使用原创金色笑脸、
红色怒脸与开源字体生成的文字贴图，不提取原游戏资源。

功能：
- 依据 ESO 真实同伴好感度增减事件、原生提示回调和实际好感度数值变化
  的备用检测触发右上角淡入淡出提示，重复消息自动去重。
- 默认「获得好感／失去好感」，可切换为「获得声望／失去声望」；
  切换仅改变显示文字，不改变实际好感度逻辑。
- 细体默认，粗体可选；适配不同尺寸的抗锯齿文字。
- 默认尺寸 80%，可调整尺寸、右侧／顶部间距和持续时间。
- 可显示真实的具体好感度变化数值；可选择替换原生好感度提示，
  自定义提示未成功接收时保留原生提示。
- 支持中英文及设置内预览；其他拾取消息和游戏逻辑不受影响。

仅 PC／Mac；依赖 LibAddonMenu-2.0 r43 或更新版本，需要单独安装。
解压到 AddOns，旧合并版 CZMedievalNotifications 请移除，避免重复显示。
在游戏内通过设置 > 插件 > CZ 同伴好感度调整，或输入 /czrapport 预览。
/czrapport status 显示本地事件及提示诊断信息。
本插件与 CZ Hare Alerts 独立，无需安装后者。
AI 辅助研究、代码、原创图像和自动检查。完整声明见 COPYRIGHT.txt。
本作品不属于 ZeniMax 或 Warhorse 官方产品，亦不代表获得官方认可。
