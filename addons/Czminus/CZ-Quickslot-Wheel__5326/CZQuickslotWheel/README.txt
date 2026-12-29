CZ QUICK SLOT WHEEL / CZ 快捷轮盘美化
Version 1.1.0 (PC/Mac keyboard/mouse), author @CZminus

AI DISCLOSURE
AI was used to research public UI behavior, generate Lua code and create
the original procedural geometric wheel textures. The release was checked in a simulated Lua environment and against the
public API/UI sources; this is not a certification or live-client test.

VISUAL INSPIRATION AND DISCLAIMER
This independent cosmetic project includes six original themes:
* Cinematic: inspired by Grand Theft Auto V (Rockstar Games /
  Take-Two Interactive).
* Frontier: inspired by Red Dead Redemption 2 (Rockstar Games /
  Take-Two Interactive).
* Neon Grid: cyberpunk visual inspiration from Cyberpunk 2077
  (CD PROJEKT RED).
* Silver Grimoire: dark-fantasy visual inspiration from The Witcher 3:
  Wild Hunt (CD PROJEKT RED).
* Holographic Hunter: futuristic visual inspiration from Horizon
  Forbidden West (Guerrilla / Sony Interactive Entertainment).
* Clockwork Brass: independent bronze-and-gear design inspired by
  the general Dwemer/clockwork aesthetic of The Elder Scrolls universe
  (ZeniMax / Bethesda).

All wheel geometry, engraved marks, texture patterns and decorative
effects are independently generated original artwork. No extracted
game textures, fonts, screenshots, audio, code, logos or proprietary
assets from any of these games are distributed. This unofficial free
fan project is for non-commercial entertainment, not a product of
any of these rights holders. All trademarks and IP belong to their
respective owners; no official affiliation, sponsorship, endorsement,
or transfer of intellectual-property rights is implied.

REQUIRED LIBRARY
LibAddonMenu-2.0, PC/Mac AddOnVersion 43 or later, separately installed.
https://www.esoui.com/downloads/info7-LibAddonMenu-2.0.html
No other add-on dependency. No external application, network request,
audio, or client-file editing is required.

FEATURES
* Cinematic wheel (default): eight lightly smoked translucent sections, thin white dividers,
  a single dark outer edge, transparent center, and a blue selected
  outer arc with smooth crossfade. The diameter is about 9% larger
  than 1.0.0. Optional background dimming defaults to 8%. Current quickslot is visually indicated before directional input, without
  changing selection. Item controls are visually moved to the ring midpoint
  (radius 168 instead of 150), using explicit anchors after native layout; their original anchors are restored with
  the Classic theme or on closing. Native item icons, counts, cooldowns,
  category labels, accessibility hotkeys and selected-item text remain.
* Inventory, Collections and Emotes assignment wheels use the same skin.
  Native click, drag, drop, tooltip, validity callout and assignment
  behavior are unchanged; the native menu underlay is preserved.
* Frontier: worn charcoal, ivory print-style lines and burgundy selection.
* Neon Grid: angular holographic panels, crimson/cyan edge lights and
  slowly rotating scanner marks.
* Silver Grimoire: dark metal, original engraved symbols and gold edge.
* Holographic Hunter: translucent blue geometric hologram and scan arcs.
* Clockwork Brass: bronze panel engraving, moving outer gear and warm
  gold selection. Decorative movement can be disabled independently.
* Classic (original): instantly restore native appearance. All themes
  share the same native input and slot geometry. The theme registry
  can accommodate additional original skins.
* Live interactive preview in Add-On Settings: real current quickslot
  icons and item counts, change style and opacity in real time, and
  hover a slot to preview its highlight. The preview never uses items.
* Adjustable wheel opacity and background dimming (0 = disabled).
* English and Simplified Chinese, automatic or manual language
  selection. Manual language changes take effect after /reloadui.

INSTALLATION / USE
Extract CZQuickslotWheel into the ESO live/AddOns directory, with
LibAddonMenu-2.0 separately installed. Hold the existing utility wheel
button (Q by default on keyboard) as usual. Other utility categories
use the native category-switch bindings. The addon does not bind keys,
use items, change the selected slot, alter the camera, slow time, or
modify persistent ESO system settings.
/czwheel            Open settings
/czwheel cinematic  Select cinematic skin
/czwheel classic    Restore original appearance
/czwheel status     Show last measured visual positions for HUD and assignment wheels

COMPATIBILITY
Targets the native keyboard eight-slot utility wheel and the keyboard
assignment wheels in Inventory, Collections and Emotes.
Other radial menus (fishing, target marker, etc.) and gamepad mode are
unchanged. The native wheel continues handling all player input.
The addon draws a mouse-disabled background beneath native entries
and reads the native selection. It temporarily suppresses the two
native wheel background textures only while its own skin is visible.
The original alphas and any owned slot anchor offsets are restored on
closing or selecting Classic; if
another skin modified the backgrounds, the addon yields for that
opening. Avoid enabling competing utility wheel skins at the same
time. No claim of console or future client compatibility is made.
Live-client appearance, timing and compatibility remain to be tested.

CREDITS / REFERENCES
ZeniMax Online Studios: public ESO UI/API and native utility wheel.
ESOUI community mirror of the public client UI, API 101051:
https://github.com/esoui/esoui/blob/live/ESOUIDocumentation.txt
https://github.com/esoui/esoui/blob/live/esoui/ingame/utilitywheel/keyboard/utilitywheel_keyboard.lua
https://github.com/esoui/esoui/blob/live/esoui/ingame/utilitywheel/utilitywheel_shared.lua
https://github.com/esoui/esoui/blob/live/esoui/ingame/utilitywheel/keyboard/assignableutilitywheel_keyboard.lua
https://github.com/esoui/esoui/blob/live/esoui/ingame/quickslot/keyboard/quickslot_keyboard.lua
https://github.com/esoui/esoui/blob/live/esoui/ingame/collections/keyboard/collectionsbook.lua
https://github.com/esoui/esoui/blob/live/esoui/ingame/playeremote/keyboard/playeremote_keyboard.lua
https://github.com/esoui/esoui/blob/live/esoui/libraries/zo_radialmenu/zo_radialmenu.lua
https://github.com/esoui/esoui/blob/live/esoui/libraries/zo_radialmenu/zo_radialmenucontroller.lua
https://github.com/esoui/esoui/blob/live/esoui/libraries/zo_templates/windowtemplates.xml
LibAddonMenu-2.0: Seerah, sirinsidiator and contributors.
https://github.com/sirinsidiator/ESO-LibAddonMenu
Other community projects consulted for feature comparison only (not
dependencies or sources of copied code or artwork):
ESOPie - Extensive Quickslots: FiveStar
https://www.esoui.com/downloads/info3132-ESOPie.html
Greymind Quick Slot Bar: bsrealm and ivanwfr
https://www.esoui.com/downloads/info258.html
LibRadialMenu: M0R
https://www.esoui.com/downloads/info4297.html
Visual design references (concept inspiration only; no assets or code copied):
Grand Theft Auto V and Red Dead Redemption 2: Rockstar Games / Take-Two.
https://media-rockstargames-com.akamaized.net/rockstargames-newsite/img/manuals/en_us/RDR2-PC-MANUAL-EN.pdf
Cyberpunk 2077 and The Witcher 3: Wild Hunt: CD PROJEKT RED.
https://cdn-l-thewitcher.cdprojektred.com/media/TW3/Pdf/Manuals/PC/The_Witcher_3_Wild_Hunt_Game_Manual_PC_GB.pdf
Horizon Forbidden West: Guerrilla / Sony Interactive Entertainment.
Weapon-wheel design exploration: Taylor Wright.
https://redlamp.org/work/horizon-forbidden-west/
Clockwork Brass is an independently drawn fantasy mechanical theme
inspired by the general Elder Scrolls clockwork/Dwemer setting.
ESOUI upload guidelines and prohibited behavior:
https://www.esoui.com/forums/showthread.php?t=10790
https://www.esoui.com/forums/showthread.php?t=9865
Original addon code and procedural textures by @CZminus with AI
assistance; no third-party source code is bundled.

COPYRIGHT NOTICE
This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.
This independently developed addon is unsupported by ZOS and is
subject to the ESO Add-on Terms.
https://account.elderscrollsonline.com/add-on-terms

简体中文
CZ 快捷轮盘美化为原生键鼠快捷轮盘提供 GTA V 武器轮盘启发的原创
电影风格：八个灰色半透明分区、细白分割线、蓝色选中外圈及连续淡入淡出。
中心完全透明，轮盘直径扩大约 9%，背景暗化默认 8%。
1.0.3 修正实机锚点定位并美化背包、收藏和表情分配轮盘，
原生拖拽、放置、提示和分配行为保持不变。切回经典后还原位置。保留游戏原生图标、数量、冷却、快捷键、选择及切换分类。
默认电影轮盘，可在设置里自由切换经典原版；支持实时物品轮盘预览，
鼠标放到预览物品槽上即显示选中高亮。实时预览不会消耗物品。
1.1.0 新增西部荒野、霓虹网格、银色魔典、全息猎人和锻莫黄铜五种原创风格。
霓虹、全息及机械的扫描或齿轮可缓慢转动，动态装饰可独立关闭。
全部风格覆盖游戏内快捷轮盘，以及背包、收藏和表情的分配轮盘。
支持调整轮盘透明度、背景暗化强度、语言（自动、英文、简体中文）。
语言切换需重载界面，风格和透明度即时生效。
依赖 LibAddonMenu-2.0（PC/Mac AddOnVersion 43 或以上）。
安装后默认长按 Q 查看。/czwheel 打开设置，/czwheel classic 恢复原版，
/czwheel status 查看状态。不修改游戏速度、相机或系统设置。
仅为非商业娱乐原创美化，未提取任何其他游戏素材，无官方关联。
实机表现仍需测试；不建议与其他原生快捷轮盘皮肤同时使用。
