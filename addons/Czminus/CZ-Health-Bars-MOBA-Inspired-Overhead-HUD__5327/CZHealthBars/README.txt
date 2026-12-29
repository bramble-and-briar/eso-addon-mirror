CZ HEALTH BARS / CZ 头顶血条美化
Version 1.0.5 | @CZminus | PC/Mac (ESO API 101051)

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
not alter game settings, native action bars, nameplates, camera, speed
or combat behavior. Other addons may coexist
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
- Optional brief damage-loss trail; the filled health length updates
  immediately to the native reported value. No estimated future damage.
- Width, size and opacity; combat-only option, hide while dead, head and
  mount height, screen offsets, optional fixed fallback (off by default).
- Own and PvE party overhead tracking based on public world coordinates,
  not an exact skeleton joint. This is a screen-space UI overlay, not a
  visible 3D world marker. It hides on HUD exit, loading, unavailable
  projection and off-screen conditions unless fixed fallback is enabled.
- Original ESO mode turns off the extra overlay; the native UI is never
  modified or hidden. Theme registry leaves room for future styles.
- Team members receive blue segmented health and a matching badge and
  resource rows (same default dimensions as your own), separately
  configurable size, estimated height, and 5–35 m range. Same-world,
  same-instance, same-layer, online, non-hostile, alive and non-stealthed
  party members only; no projection through intentionally hidden units.
  No enemy markers, no ungrouped players. Party overlays are disabled
  in AvA, Imperial City, battlegrounds and duels.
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
strict same-instance, range and stealth filters. Engine nameplates remain
unchanged. The party overlay never operates in PvP. Very close camera or
first-person views may fail projection and hide the bar. The native
health bar or competing overlays may visually overlap; their settings
are left untouched. Designed using API 101051, not certified by ESOUI or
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
这是 AI 辅助开发、非商业独立原创美化，无任何官方关联，
不包含英雄联盟提取素材。实机表现仍需测试。
