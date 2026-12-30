CZ HEALTH BARS / CZ 头顶血条美化
Version 1.0.10 | @CZminus | PC/Mac (ESO API 101051)

DESIGN REFERENCE
League of Legends official patch notes describe the visual concept of gray health:
https://www.leagueoflegends.com/en-us/news/game-updates/patch-12-23-notes/
Dr. Mundo and Heart Zapper are Riot Games intellectual property. No affiliation or extracted assets.

AI DISCLOSURE
AI assisted with research, Lua generation, original interface design,
and offline regression checks. Previous in-game author feedback informed
iterations; no comprehensive live-client compatibility certification is
claimed for this release.

REQUIRED LIBRARY
LibAddonMenu-2.0, PC/Mac AddOnVersion 43 or later, installed separately.
https://www.esoui.com/downloads/info7-LibAddonMenu-2.0.html

OPTIONAL LIBRARIES FOR PARTY MAGICKA / STAMINA
LibGroupResources (2.0.0 or newer recommended) by sirinsidiator:
https://www.esoui.com/downloads/info4402-LibGroupResources.html
LibGroupBroadcast (the library's required transport):
https://www.esoui.com/downloads/info1337-LibGroupBroadcast.html
They must be installed separately by clients that want to receive and
share resources, with the library's resource protocols enabled.
CZ Health Bars reads only the published handler API; it does not
declare a protocol, send packets or modify library configuration.
The separate LibGroupResources library shares the installing player's
resource data with the current group. Without new shared data or the
libraries, group health remains usable and the other rows are hidden.

PURPOSE
A small, original MOBA-inspired overhead resource overlay for your own
player character and eligible PvE party allies. It uses the public ESO
API for own health, magicka, stamina and level or earned Champion Points,
and grouped players' available health and level. Other party resources
are displayed only from the optional shared-resource library. No enemy
or ungrouped player positions, hidden enemy data or enemy resources. CZ
Health Bars does not itself broadcast data or automate combat, and does
not alter native action bars, name text, enemy health bars, camera, speed
or combat behavior. The optional duplicate-party-bar feature temporarily
changes only the normal group-member healthbar visibility setting. Other addons may coexist
but their layouts may overlap visually.

FEATURES
- Default Rift / MOBA-inspired theme: gold-edged dark level badge,
  large green health bar, black health segment dividers and thinner blue
  magicka and golden stamina bars; stamina color can be green instead.
- CP number for level-50 characters with earned CP, actual level for
  pre-50 characters. The badge and individual resource rows can be hidden.
- Health grid defaults to fixed 1,000-HP divisions, never auto-adjusted.
  Manual 2,000 / 5,000 / 10,000 alternatives are available. Automatic
  choices from older versions migrate to 1,000. Shield scale divisions
  use the same real units across the combined fill. For performance, the
  lazily allocated display shows at most 256 true-value dividers; very
  dense lines can share physical pixels instead of silently changing
  their unit value. Moving overhead widgets align to the physical-pixel
  grid; all divider textures enable native pixel rounding with at least
  one physical pixel of width, including scaled and party bars.
- Optional white damage-absorption shield overlay (enabled by default).
  The native aggregate absorb value is drawn as a full-height gray-white
  segment directly after the green/blue health fill, in the same row.
  When current health plus shield exceeds normal max HP, the display
  denominator expands to their sum: at full health a 22,258 HP character
  with 38,007 shield displays about 37% green and 63% white. No separate
  ribbon above the bar. Actual health data is never changed; the visual
  scale returns to normal as the shield expires or is consumed. Black
  dividers follow the same visual scale, retaining their fixed HP units.
  Actual health loss alone triggers the damage afterimage. The white
  shield disappears when the native event removes remaining absorption.
  Both own and eligible PvE party shields initialize from the native
  aggregate snapshot, then follow exact-tag filtered add/update/remove
  events, with native sequence checks and a 250 ms reconciliation read.
  Transient missing/zero snapshots cannot erase an event-confirmed active
  shield. Partial loss and overlapping shields retain remaining capacity;
  actual depletion clears it. Death, group changes and zone/load reset
  cached state. A positive subpixel shield retains one UI pixel in the
  same row for readability; numerical values are not inflated. No new protocol.
- Optional Trauma (healing absorption) overlay, enabled by default.
  Version 1.0.8 uses a subdued neutral gray style inspired by the
  visual language of Dr. Mundo's W (Heart Zapper) gray health in
  League of Legends; the previous blue-gray palette remains selectable.
  Purely cosmetic: ESO Trauma is still a healing-absorption debuff,
  not the recoverable damage mechanic from League of Legends. This
  addition uses an original palette and no extracted game assets.
  Version 1.0.9 adds a separate optional thin red outline (default
  enabled) around the actual Trauma extent, for either color style.
  One physical pixel, inward aligned; black grid remains visible inside.
  The outline shrinks/disappears with healing absorption and does not
  cover the adjacent white shield. For less than one available physical
  pixel, preserve the gray fill without drawing an overlapping border. Native ATTRIBUTE_VISUAL_TRAUMA values for the player and
  eligible PvE allies recolor the rightmost portion of displayed current
  health, contrasting with the white damage shield. Healing reduces this
  overlay without raising HP until absorption has been consumed. Trauma
  never adds effective health, alters the white shield, changes grid units,
  or triggers a false damage trail. Display is capped to existing HP;
  optionally show the full remaining numeric Trauma value above the bar
  (off by default). Both effects have independent lifecycle caches and
  exact-tag event filters. A newer sequenced zero clears Trauma; missing
  or unordered snapshots do not override event-confirmed state. The same
  eligibility and PvP restrictions apply to allies. Native UI remains intact.
  Settings preview contains sample Trauma and white shield values.
  /czhealth status includes native Trauma lifecycle diagnostics.
- Optional brief damage-loss trail; the filled health length updates
  immediately to the native reported value. No estimated future damage.
- Width, size and opacity; combat-only option, hide while dead, head and
  mount height, screen offsets, optional fixed fallback (off by default).
- Own and PvE party overhead tracking based on public world coordinates,
  not an exact skeleton joint. This is a screen-space UI overlay, not a
  visible 3D world marker. It hides on HUD exit, loading, unavailable
  projection and off-screen conditions unless fixed fallback is enabled.
- Original ESO mode turns off the extra overlay and restores the previous
  native party-healthbar visibility if this add-on temporarily hid it.
  Theme registry leaves room for future styles.
- Team members receive blue segmented health and a matching badge and
  resource rows (same default dimensions as your own), separately
  configurable size, estimated height, and 5–35 m range. Same-world,
  same-instance, same-layer, online, non-hostile, alive and non-stealthed
  party members only; no projection through intentionally hidden units.
  No enemy markers, no ungrouped players. Party overlays are disabled
  in AvA, Imperial City, battlegrounds and duels.
- Hide duplicate native party health bars (new in 1.0.10; default automatic).
  The native settings API controls the entire group-healthbar category, not
  individual unit tags. When a custom PvE party bar is visible for 200 ms,
  hide the group's original overhead health bars with the official
  DO_NOT_SAVE_TO_PERSISTED_DATA option; restore the exact previous native
  visibility choice when all overlays stop, the group changes/leaves,
  HUD closes, projection is unavailable, PvP begins or the option is off.
  No permanent settings save, no changes to player/enemy health bars,
  group frames, name text, or global healthbar settings. Automatic mode
  may also temporarily hide the original bar of a teammate outside the
  overlay range. Complete coverage mode instead hides originals only
  when all local online group members have an overlay. Off leaves the
  native setting untouched. External changes to the native setting are
  respected rather than repeatedly overwritten. If the non-persistent
  API is unavailable the original bars remain visible as configured.
- Shared blue/cyan Magicka and gold/green Stamina rows appear only when
  reported by the optional library. Its percentages are last-known,
  quantized values, not exact live pools. Unavailable or older than
  30 seconds are hidden, never shown as false zero/full.
- English/Simplified Chinese; live own and party settings preview
  (example values).
- Unit/power event filters; position refresh only while eligible HUD
  scenes are visible. No external program, direct file IO or independent network requests.

INSTALL
Extract CZHealthBars into Documents/Elder Scrolls Online/live/AddOns.
PC/Mac only: the release uses a .txt manifest, not a console .addon.
When updating a test build, remove the old CZHealthBars AddOns folder
before extracting; leave SavedVariables untouched. Install the required library. Run /reloadui if updating an existing
installation; a first-time addon may require full game relaunch.
In Add-On Settings > CZ Health Bars, adjust the estimated head height
and mounted extra height if the bar is not centered above the model.
Commands: /czhealth (settings), /czhealth toggle, /czhealth status.

LIMITATIONS
This is a 2D screen overlay for your own character and eligible PvE party allies. ESO's public APIs do not
provide the exact player head bone or allow replacing the engine's
rendered nameplates. The approximate point can vary with character race,
camera, mounts, terrain and display scaling. No occlusion detection;
party positions use only the native current-group API and are subject to
strict same-instance, range and stealth filters. Engine name text remains unchanged. The party overlay never operates in
PvP. Very close camera or first-person views may fail projection and hide
the bar. The optional native group-bar visibility setting is category-wide;
individual native overhead controls cannot be addressed by this add-on.
Competing add-on overlays may still overlap; their settings are untouched. Designed using API 101051, not certified by ESOUI or
ZeniMax. Actual client testing is required.

CREDITS / SOURCES
Visual inspiration: League of Legends, Riot Games. The common MOBA
layout (level badge, segmented health, resource rows) inspired this
independently constructed design. No Riot game textures, logos, fonts,
screenshots, sounds, artwork, or source code are included in this addon.
Public visual-reference research:
https://wiki.leagueoflegends.com/en-us/Health_bar
https://wiki.leagueoflegends.com/en-us/Shield
https://wiki.leagueoflegends.com/en-us/Health
https://wiki.leagueoflegends.com/en-us/Mana
https://www.leagueoflegends.com/en-sg/news/game-updates/patch-2025-s1-3-notes/
Public ESO UI/API reference and native attribute bar/scene semantics:
https://github.com/esoui/esoui/blob/live/ESOUIDocumentation.txt
https://github.com/esoui/esoui/blob/live/esoui/ingame/optionspanels/optionspanel_nameplates_shared.lua
https://github.com/esoui/esoui/blob/live/esoui/ingame/playerattributebars/playerattributebars.lua
https://github.com/esoui/esoui/blob/live/esoui/ingame/unitattributevisualizer/modules/powershield.lua
https://github.com/esoui/esoui/blob/live/esoui/ingame/unitattributevisualizer/modules/unitattributevisualizermodulebase.lua
https://github.com/esoui/esoui/blob/live/esoui/ingame/scenes/ingamescenemanager.lua
https://github.com/esoui/esoui/blob/live/esoui/libraries/zo_pixelunits/zo_pixelunits.lua
The player-head projection math is adapted from the author's own
CZ Danger Alert addon, credited here; no dependency on it.
Player Role Indicator (Parietic, GlandePas) was reviewed for feature
comparison / native group position limitations; no code or art copied.
https://www.esoui.com/downloads/info2703-PlayerRoleIndicator.html
Group resources public API and group data restrictions:
https://github.com/sirinsidiator/ESO-LibGroupResources/blob/main/src/PublicApi.lua
https://github.com/sirinsidiator/ESO-LibGroupResources/blob/main/src/GroupResourceManager.lua
https://www.esoui.com/forums/showthread.php?p=55597
https://esoui.com/forums/showthread.php?p=43043
LibGroupResources, LibGroupBroadcast and GroupResources: sirinsidiator
and contributors. Reviewed their public API and usage, no library source
code is bundled. This addon does not implement its own broadcast.
LibAddonMenu-2.0: Seerah, sirinsidiator and contributors.
https://github.com/sirinsidiator/ESO-LibAddonMenu
Original Lua/geometry and solid-color texture by @CZminus with AI
assistance. The font used is a runtime ESO font; no font is redistributed.

COPYRIGHT / DISCLAIMER
This independently developed, free, non-commercial fan project is
intended for entertainment. It is not an official Riot Games, League
of Legends, Bethesda or ZeniMax product. Game names identify inspiration;
all third-party trademarks and intellectual property remain the property
of their respective owners. No ownership, authorization, affiliation,
sponsorship or endorsement is claimed. No extracted third-party game
assets are distributed. A disclaimer does not grant third-party rights.

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.
Subject to the ESO Add-on Terms:
https://account.elderscrollsonline.com/add-on-terms
ESOUI upload guidelines:
https://www.esoui.com/forums/showthread.php?t=10790
https://www.esoui.com/forums/showthread.php?t=9865
PC-only manifest guidance: https://www.esoui.com/forums/showthread.php?p=51419

简体中文
CZ 头顶血条美化为自身第三人称角色提供原创英雄联盟风格的头顶
生命（绿色黑网格）、魔力（蓝色）、耐力（金黄色，可改绿色）条。
满级角色显示实际已获得 CP 数字，未满级显示角色等级。
可调整宽度、整体大小、透明度、各属性条；默认固定每1000生命值一格，
可手动选2000/5000/10000，不再自动分格。
可选择仅战斗显示以及死亡时隐藏，受伤尾迹可关闭。
设置内提供实时预览和中英文切换；/czhealth 打开设置。
正式 PC/Mac 版使用 .txt 清单（不支持主机），从测试版升级时先删除
AddOns 里的旧 CZHealthBars 文件夹再解压，保留 SavedVariables。
头顶位置根据自身公开世界坐标估算，可分别微调头顶和骑乘高度。
默认不可投影时隐藏，不替换游戏原本属性条或姓名板。
1.0.1 支持 PvE 同队成员蓝色分格生命条和等级/CP 框，默认尺寸与自己一致。
队友魔力、耐力需参与共享的玩家单独安装 LibGroupResources 及
LibGroupBroadcast；仅显示最近收到的百分比，超过 30 秒无更新即隐藏。
未安装库时仍显示真实原生生命值，不补造蓝量或耐力。可独立开关队友、
调整大小、距离、高度。只显示同世界、同实例、同分层、在线、存活、
非敌对且非潜行的队友；战场、帝都、联盟战及决斗中禁用队友覆盖。
不读取敌方坐标，不绘制敌人血条。
默认开启白色吸收护盾叠层。1.0.4 白盾与生命条同排，接在绿色/蓝色
生命右侧；当前生命加护盾超过最大生命时按两者实际比例压缩显示，
不再绘制上方白色细条。真实生命值不变，护盾消耗后生命条恢复。
自身及有公开原生护盾数据的 PvE 队友均支持，无需额外共享协议。
实时预览展示两者比例，护盾叠层可单独关闭。
1.0.3 修正复活屏障等护盾在仍有吸收量时提前消失的情况。
使用原生护盾新增、更新、移除事件的序列号记录剩余吸收量，
并以较新有效的原生快照校准；接口暂时读不到或返回无效零值
不会清除已确认的护盾。真正消耗、移除时缩短/清除；极小正值仍保留同排可见白色像素。
/czhealth status 包含额外护盾诊断。
该用户实机问题的修复需再次在游戏内验证。
1.0.5 修正转动视角时细黑格像素采样导致的部分线条闪失。自身和队友
血条定位按实际物理像素对齐，分格线至少一个物理像素宽，仍保持每格
1000点的真实默认间距。/czhealth status 可查看分格数量和像素倍率。
1.0.7 增加重创盾（治疗吸收）叠层，默认开启，自身与符合条件的
PvE 同队成员均可显示。重创覆盖实际生命右侧，治疗后逐步缩短；
白色伤害盾仍在其右侧，两个效果相互独立，不改变血量、黑格或伤害尾迹。
超过当前 HP 的重创会覆盖当前生命全部；可在设置中开启额外的真实剩余
重创数字（默认关闭）。原生事件与聚合数据分别追踪两个效果，重创清除后
自动恢复原绿色或蓝色血条；不增加依赖库或共享协议。
1.0.8 默认重创盾改为参考英雄联盟蒙多 W（Heart Zapper）灰色生命值的
原创中性深灰样式，与亮白伤害盾更明显区分。可在设置切换回上一版蓝灰色。
仅借鉴视觉语言，不复制技能机制；ESO 治疗吸收逻辑和真实 HP 保持不变。
英雄联盟、League of Legends、Dr. Mundo、Heart Zapper 归原权利人
Riot Games 所有；没有使用其提取素材。
1.0.9 为两种重创盾视觉样式增加独立的细红框开关（默认开启）。
约一个物理像素，向内对齐，只描重创盾范围，不覆盖相邻白盾，
黑格内部保留；极窄不足一个完整物理像素的重创只保留灰色填充。
红框随剩余重创盾缩短并在消除后隐藏，不修改任何数值或依赖。
这是 AI 辅助开发、非商业独立原创美化，无任何官方关联，
不包含英雄联盟提取素材。实机表现仍需测试。

1.0.10 新增「自动隐藏重复的原生队友蓝条」，默认自动。ESO 公开设置只能
按整组队友血条类别隐藏，不能逐个控制：自动模式在任意美化队友血条实际显示时
临时隐藏整组原生蓝条；完整覆盖模式在同场队友全部拥有美化条时才隐藏；关闭则
完全保留原生蓝条。离队、PvP、退出 HUD、投影失败、关闭插件或覆盖不可用时
恢复原来的显示选项，不永久保存游戏设置。敌人红条、姓名文字、左侧队伍框、
自身原生血条不受影响。仅新增这项视觉去重逻辑，其余 1.0.9 功能保持不变。
