CZ MiniMap 1.0.0 / CZ 峡谷小地图
Author: @CZminus
AI-assisted, independent original MOBA-inspired interface.
PC/Mac Update 51 (API 101051), keyboard/mouse only. First public release based on beta.6.
CZ Combat HUD is NOT required, and this package does not change its files.

INSTALL
Exit ESO, extract only the CZMiniMap folder into Documents/Elder Scrolls
Online/live/AddOns. Install LibAddonMenu-2.0 r43+ separately. Restart ESO.
Optional ultimate tracking: install LibGroupCombatStats and its own listed
dependencies; compatible group members must share their own Ultimate data.
Do not install another copy of LibGroupCombatStats inside this addon.
Enable CZ MiniMap and configure from Settings > Add-Ons > CZ MiniMap.
Keep existing SavedVariables when upgrading from beta builds.
Required: LibAddonMenu-2.0 r43+ (sirinsidiator, Seerah).
Optional: LibGroupCombatStats (m00nyONE; install its own dependencies,
including LibGroupBroadcast and the PC/Mac LibCombat dependency);
HarvestMap (Shinni; install its normal dependencies). None are bundled.
https://www.esoui.com/downloads/info7-LibAddonMenu-2.0.html
https://www.esoui.com/downloads/info4024-LibGroupCombatStats.html
https://www.esoui.com/downloads/info57-HarvestMapEsoheadMarkers.html

FEATURES
- Square bottom-right minimap: original antique-brass trim, dark jade
  inset, beveled upper-left ornament; built with original DDS artwork.
- Uses the native public map tile, normalized position and visible map
  marker APIs. North-up, adjustable view zoom and screen scale.
- Player camera heading arrow; visible same-map teammate pins with a
  teal border. Known/nearby native POIs, wayshrines, native visible
  quest pins and personal waypoint (where the normal map provides them).
- Left-click opens native world map; right-click places a personal
  waypoint with the native waypoint interface, mouse wheel or +/- zoom.
  The M button opens the native world map. No automatic movement, group pings,
  inaccessible enemy positions, or unsupported real-time map information.
- Party portraits: up to four players per row; extra rows stack above.
  Does not show self, does not assume four players, handles trial groups.
  Choose illustrated race/class/gender portraits, native class emblem,
  or native selected group role (tank, healer, damage); unknown role or
  identity is not guessed.
- Actual party health, optional secondary resource bar when native data
  exposes a valid maximum (Magicka, or Stamina if Magicka unavailable).
  Level/CP, offline/dead status and tooltip. Includes a native power-pool
  and recent power-event fallback. Unknown health retains an empty bronze
  frame with a question mark; never fabricates health.
- Ultimate sphere: green when last shared points meet a reported cost
  of at least one slotted bar, gray when below that cost (including zero),
  dark with '?' if no usable shared report or offline. Library only sends
  changed values, so unchanged reports do not automatically expire during
  the same online group membership. Costs/points are rounded by the library;
  this reflects reported readiness, not necessarily the exact active bar
  or actual ability usability.
  Optional LibGroupCombatStats integration uses its documented API.
  Default is receive-only; no new group broadcast protocol or map-ping
  transport. Explicit opt-in setting enables that library's normal
  group-only ULT sharing on /reloadui. Other addons may independently
  enable sharing via the same library. If nobody shares, health and map
  still work; unknown ult spheres are not mislabeled.
- Settings: separate map/team display, zoom, scale, lock, position reset,
  pin categories, portrait modes, health/resource visibility. Map marker
  size is adjustable separately (80–280%, default 180%); map zoom 1–9×, default 5×.
  Both slider defaults occupy their midpoint; existing settings are kept.
- Mirrors enabled standard third-party map pins from the native map pin
  manager, including compatible lorebook and skyshard add-ons.
  Respects enabled filters, visible local state, tint and sprite coordinates.
  Data is limited to pins actually exposed by the native manager; addons
  that only create special UI overlays or suppress pins outside the world
  map may need their map opened once or may not be supported. Third-party
  pins disabled in PvP maps. 450 visible custom-pin cap for performance.
- Direct optional HarvestMap 3.16.13 integration: reads the actual addon map
  cache, map-filter profile and icon layout, including UNKNOWN resource nodes.
  Respects configured map visibility, heatmap, node-type filters, spawn
  filter and nearby distance. Does not modify HarvestMap, fetch external
  node data, invent locations, or expose a hidden real-time resource.
- Map tiles and markers share one sampled subpixel viewport, atlas clipping
  preserves the real center instead of pushing icons against the frame,
  and the render update targets ~60 Hz. Native/static data refresh stays
  throttled; spatial buckets limit dense custom-pin work.
- Native quest search circles and antiquity search-region polygons are
  shown when the game exposes these areas for the current map; optional
  independent settings respect the native map's filters. These are search
  regions, not exact concealed quest or excavation locations.
  On teleport, interior floor or zone changes, previous map markers and
  snapshots are discarded and the native map refreshes automatically, even
  when the game has already selected the destination map. No need to open
  the world map; native markers wait for the refresh to succeed.
  Native city locations (services, merchants, crafting) are directly read
  via the visible map-location API. During actual world-map display, standard
  custom pins are captured by matching map identity (ID, zone and floor);
  temporarily reuse them if
  the addon releases them on close (up to 120s, respects current filters).
  /czminimap unlock | lock | reset | toggle | debug
- Overlapping native keyboard loot history temporarily shifts beside the
  map; restores the player HUD anchor when hidden or disabled. Optional
  setting; no native saved HUD position is changed.
- When precise player coordinates are unavailable, the matching map can
  still be displayed without inventing a player marker. /czminimap debug
  reports map tile counts, load state, path and API errors.
- Does not replace native action bars or native group frames. Hides in
  regular menus, death/reincarnation, loading, and gamepad mode.
  Native full map stays intact. The ESO world map is a shared state;
  run only one active minimap addon at a time. CZ Map Styles may affect
  the native map's texture style, and interactions require in-game
  testing. U52's announced native minimap is not yet supported.

Test status: Lua syntax and offline mock assertions passed; actual
rendering, map changes/pins, remote data availability and group sharing
must be confirmed in the ESO client. Preview is an illustrative mock-up
using the bundled UI and portraits, not an in-game screenshot.

中文
独立插件，保留 CZ Combat HUD 原版，不依赖它。安装需要
LibAddonMenu-2.0 r43+。1.0.0 正式版（基于 beta.6），推荐退出游戏后安装。
右下角方形金属深绿边框，实时读取原生 ESO 地图；可调缩放、位置、
缩放默认5倍（1–9倍），地图图标大小默认180%（80–280%），两者均可独立调整。兼容大地图标准插件标记，遵循大地图筛选；HarvestMap 3.16.13 复合标记专门适配（包含未知采集节点），遵循其地图过滤与显示距离等设置。PvP 区域不复制其他插件标记。
支持原生任务搜索圈和古物搜索区域，按游戏公开范围渲染，不显示隐藏的具体挖掘点。标记和贴图使用统一亚像素坐标与裁剪。显示地标、神龛、原生任务标记、队友、个人路标。左键或点击 M 按钮打开原生大地图，
右键放置个人路标，滚轮或 +/- 缩放。地图不会显示游戏未提供的敌人。
小地图上方队友头像每行最多4个，试炼多人向上新增行；可切换原创职业种族
性别头像、原生职业徽记或队伍职责。血量读取原生；魔力/耐力仅在API
有实际数据时显示。离线或死亡标记及等级/勇士点可查看。
大招共享点数就绪绿球，未就绪（包括零点）灰球，无数据或离线用深色问号。
不因共享点数长时间不变而显示问号；数值为共享库的近似报告。
新增城镇服务地标及大地图实际显示时的标记缓存；仅匹配同一地图且筛选开启时临时使用。需要兼容
LibGroupCombatStats（例如 HodorReflexes）的队友共享数据，非强制。
它只能确认至少一栏终极点数是否足够，不保证技能在当前栏可施放。
插件默认仅接收；用户在设置明确启用共享后，按库原生机制组内共享，
需要重载UI。其他插件可能独立开启共享。本插件不传输 DPS/聊天或
个人头像，不新增广播协议，不读取插件外文件。
本版本不替换游戏原生队伍框、技能栏或大地图；只在正常键鼠 HUD 显示。
传送、跨地图和楼层自动清除旧标记，刷新匹配的新地图；无需为此打开大地图。
拾取提示默认自动避让小地图，隐藏或关闭功能时恢复原生位置。
地图贴图无数据时可输入 /czminimap debug，查看贴图数量和加载状态。
请避免同时启用多个小地图插件；未来官方 U52 小地图需要单独实测适配。
离线模拟验证已通过，实机测试仍需进行。


CREDITS & LEGAL
Independent free, non-commercial original UI fan project for entertainment
and homage, AI-assisted. See COPYRIGHT.txt and PORTRAIT_CREDIT.txt for
source acknowledgments, asset provenance, and limitations. No official game
artwork is extracted or bundled, no Riot game content, logos or assets are
used. The original native map is read via the game's normal UI API. No
commercial monetization, external services, enemy tracking or botting.
The addon is provided as-is; no guarantee of compatibility or uninterrupted
operation, subject to applicable law. No official endorsement is implied.

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.

https://account.elderscrollsonline.com/add-on-terms
https://www.esoui.com/forums/showthread.php?t=10790
https://www.esoui.com/forums/showthread.php?t=9865
