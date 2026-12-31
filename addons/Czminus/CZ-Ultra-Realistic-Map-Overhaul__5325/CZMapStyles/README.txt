CZ Ultra-Realistic Map Overhaul / CZ 超级写实地图美化
Version 1.3.15 | Author: @CZminus (PC/NA)

AI DISCLOSURE
AI tools were used to generate Lua code and original satellite-style
fan artwork, generate procedural effects, research API references,
and assist with offline validation. The author's ESO gameplay
screenshots were used as geographic and layout references. The author
tested the visual styles in ESO; compatibility across other setups
is not guaranteed.

REQUIRED LIBRARY AND SUPPORTED PLATFORM
LibAddonMenu-2.0 (PC/Mac AddOnVersion 43 or later)
https://www.esoui.com/downloads/info7-LibAddonMenu-2.0.html
Install the library separately. It is not embedded in this addon.
Target: PC/Mac keyboard/mouse world map; API 101051 (Season One).
Gamepad and console support are not claimed.

ABOUT
This is a free, non-commercial fan-made visual overhaul of two levels
of the ESO world map. The default Satellite style replaces the
appearance of the continent-level Tamriel map and the Aurbis map
with artistic satellite-inspired relief and a space-view globe.
The Classic style is always available. Each layer can be switched
independently using the dropdown to the left of the map.

Version 1.2.7 revises the Tamriel satellite terrain according to the
fictional regional climates: arid Northern Elsweyr canyons, dry
savanna and badlands transitioning to greener Southern Elsweyr,
expanded Western Skyrim snowfields, denser Valenwood and
more distinct Black Marsh wetlands. The original continent registration and navigation alignment are retained.

Version 1.2.8 synchronizes this regional terrain on the outer Aurbis
globe, and restores four small islands at locations calibrated to the
author’s native wayshrine screenshots (Betnikh, Stros M’Kai,
Khenarthi’s Roost and a Topal Sea island). The islands are original
artistic approximations, not extracted native textures.

Version 1.2.9 corrects the outer globe desert color blending to
remove green speckles and retain the original illumination/coasts.
The decorative Elsweyr dragon on the Tamriel Satellite map only
is now made from an original articulated 3D volume, rendered
through a slightly oblique orthographic camera into 40 DDS poses.
Wing elevation, wrist lag, membrane curvature, banking and tail
follow-through are baked into the poses. Native UI texture rotation
follows the smooth path tangent continuously; two adjacent poses
crossfade, with eased wingbeat-to-glide transitions and soft shadows. It is original visual
decoration, not an actual boss locator or tracker.
Version 1.3.0 further enhances relief on the Aurbis mainland with
spherical terrain lighting and ridge depth while preserving the
existing globe silhouette, atmosphere, coastlines and constellations.
Version 1.3.1 replaces the earlier approximate inland divisions with
66 carefully digitized line paths traced from the author's supplied
in-game original Tamriel map screenshot. The new partition contains
48 geographical regions (35 separate mainland districts); internal
borders follow visible reference-map separator lines, and coastal
edges are clipped to the actual original satellite artwork. Covered
or indistinct segments are artistically joined, not native engine
boundary arrays. The screenshot is a geographical reference only;
no screenshot pixels or extracted native textures are packaged.
The blue-white hover glow uses 107 pre-baked 512x512 DDS tile slices.
Every slice anchors directly to its corresponding native-aligned
satellite tile. Zoom and pan thus follow the same tile geometry
without a separately scaled overlay. Native map identity and
localized lookup are read-only; painted land may provide a visual-only
fallback when native hover has no target. Classic and automatic
navigation retain native presentation. /czmap status includes region
resolution details.

The misplaced flat northern coastal patch and two false western
ocean polygons were repaired by aligning to the supplied native
reference. The north is now a continuous snowy terrain surface;
the erroneous western shapes are restored to ocean. The affected
ocean animation mask is synchronized with the corrected coastline.

Version 1.3.2 refines the region outlines using additional native-map
screenshots from the author. Cyrodiil's outer highlight no longer
draws the Imperial City ring; Western Skyrim is resolved ahead of
generic Skyrim texture paths. Northern and Southern Elsweyr and
the Rift/Stonefalls neighboring districts use revised registered
interior borders. Seven large geographic districts without their
own playable-zone wayshrine in the supplied reference map remain
visible as terrain but do not glow on hover. The revised atlas uses
90 DDS slices, still anchored to their corresponding map tiles.
Native navigation, the satellite terrain, Aurbis and decorative
effects are unchanged. Offline validation does not replace in-game
testing of the updated map.

Version 1.3.3 restores the small snowy Bleakrock Isle at its native
wayshrine location, keeps the separate northern unopened island
unhighlighted on Tamriel, and corrects Eastmarch's offshore island
ownership. The reference-map outlines of the Systres archipelago
(Galen/Y’ffelon and High Isle/Amenos) and Auridon are refined using
original terrain art. Blackwood and Murkmire boundaries are
recalibrated and Murkmire's coastal tip is restored. Unfeatured
neighboring land remains visible without region hover. The updated
coastlines are synchronized on Aurbis and in the ocean effect mask.
The atlas has 50 geographic labels, 42 highlightable regions,
8 inactive geographic areas and 88 DDS hover slices. Native
navigation and decorative effects remain unchanged. Offline tests
do not replace in-game validation.

Version 1.3.4 restores the inland waterway extending from the
Stormhaven coast toward northern Bangkorai, as traced from the
author's original in-game map reference. The region hover masks
follow the corrected waterfront; the ocean animation mask and
Aurbis globe terrain and coastline hover are synchronized.
Grayhome is assigned a dedicated original-art island hover
instead of an adjacent mainland region. Map navigation remains
native. Offline validation does not substitute for in-game
testing.

Version 1.3.5 refines the decorative dragon's flight. An explicit
inverse UV transform aligns its nose with the continuous map-space
velocity without relying on the sign convention of native texture
rotation. The visible dragon is approximately half its previous
linear size. The original 40 articulated wingbeat poses are joined
by 32 separately animated glide poses, with wingtip flex, neck and
tail follow-through, gentle banking, and subtle scale and shadow
changes. Both transitions share the same reference pose. Two
body/shadow pairs remain active per frame. Telvanni Peninsula
regional hover is limited to its native-map active footprint; the
unfeatured northern district and northern offshore islands do
not glow. Existing terrain, globe and other effects are unchanged.
Offline tests do not substitute for in-game validation.

Version 1.3.6 introduces a second, independently modeled silver-white
dragon with swept horns, elongated plated torso, scalloped wings,
four legs, and a distinct spade tail. Both dragons continuously flap
using 40 pose textures each; the previous glide phase is removed.
Separate closed C2-continuous spline paths use arc-length timing
and curvature-driven banking across Northern and Southern Elsweyr.
The two routes are staggered and remain separated. Both visible
dragons are slightly smaller than before. Rebuilt DXT5 textures
use neutral luminance, stable per-dragon color tint, alpha-aware
edge filtering, nine mip levels, and alpha-before-visibility frame
activation to address colored pixel shimmer. No texture is swapped
while flying. The existing dragon setting controls both dragons.
Map art, zone highlights, native navigation, and other effects
remain unchanged. Offline testing does not establish live-client
texture behavior or frame rate.

Version 1.3.8 removes the silver-white dragon and restores the
1.3.6 bronze dragon's original 40-render wingbeat as the default.
The experimental exaggerated banking/folding motion from 1.3.7
is not included. An optional Measured flight setting uses 48
original-art poses with restrained broad wing motion, a slow
consistent cadence, subtle illumination and minor tail movement.
Both styles share three broad, smoothly connected routes across
Northern and Southern Elsweyr, with nearly constant travel speed,
gentle banks, correct heading and no static glide. Each style
shows no more than two frame pairs. Toggle the animation style
in Settings > Add-ons > CZ Map Styles without reinstalling.
Map terrain, region hover, and other effects remain unchanged.
The model and textures are original, not extracted game assets.

Game-specific reference:
- Official ESO Elsweyr launch and Dragon Hunt gameplay context:
  https://www.elderscrollsonline.com/en-gb/updates/chapter/elsweyr
- Alcast Elsweyr PTS dragon combat gameplay reference page:
  https://www.youtube.com/watch?v=cR8AF6s2gxs

Tamriel features evolving cloud bands and flowing sea, subtle lava
glow and volcanic ash, an optional decorative bronze dragon, and a gentle
simulated day/night lighting cycle. Aurbis features a spherical depiction of Nirn with projected
clouds, seven constellation-style realms, slowly drifting stars and
occasional meteors. The visual effects are decorative 2D/2.5D UI
overlays and animations composed from packaged DDS textures using
ESO's UI API; no external images, videos, 3D models or sound files
are loaded at runtime. Animations run only on the relevant visible
world map. Actual frame rate depends on the client.

The terrain is a fictional artistic interpretation of the game map,
not live satellite imagery, extracted heightmap data, an exact
geographic reconstruction, or a live weather report. Small islands,
rivers, coastlines and mountains may differ. Native map pins and
hit-testing, map coordinates, travel, camera, combat, and other
gameplay are not modified. No new in-world markers are created.
In the Aurbis Satellite style, a custom coastline/constellation
hover highlight temporarily replaces the mismatched native hover
visual; the native alpha is restored in Classic or when leaving
the map. The original navigation and auto-navigation remain intact.

SETTINGS
Settings > Add-ons > CZ Ultra-Realistic Map Overhaul
or /czmap settings. Language defaults to Auto (Simplified Chinese
if ESO uses a Chinese client language; English otherwise), and can
be manually set to English or Simplified Chinese. Use Apply Settings
or /reloadui for the language change to take effect.

The master dynamic FX switch retains the individual settings when
disabled. Cloud opacity (10-80%, default 38%), global clouds, per-layer
clouds, ocean, volcano, lighting, starfield drift, and meteors are
individually adjustable, including the dragon on Tamriel only. Both maps default to Satellite and effects
default to enabled. Native hover feedback remains in Satellite with
dynamic effects off. Settings are account-wide and server-specific.

INSTALL / UPGRADE
1. Install LibAddonMenu-2.0 separately with Minion or manually.
2. Extract the CZMapStyles folder to the game AddOns folder:
   Windows: Documents/Elder Scrolls Online/live/AddOns/
   Mac: the Elder Scrolls Online/live/AddOns folder.
3. Enable CZ Ultra-Realistic Map Overhaul in the add-on list.
4. Open the world map. The dropdown appears only on Tamriel/Aurbis.

When upgrading, replace the entire existing CZMapStyles folder,
not the SavedVariables file. Try /reloadui; if new texture assets
do not appear, restart the client. When upgrading from the very
early 1.0.0 texture-redirection prototype, fully exit the game
before replacing the folder to clear old client texture caches.
Switching between installed themes needs no reload or game restart.
Other addons that replace these same maps may conflict; disable them
if testing this addon. Report reproducible issues with /czmap status,
the map layer, and other map addons enabled.

COMMANDS
  /czmap settings          Open settings
  /czmap status            View current style and animation diagnostics
  /czmap satellite         Satellite style for the current map
  /czmap classic           Classic style for the current map
  /czmap tamriel classic   Restore Classic Tamriel
  /czmap aurbis satellite  Satellite Aurbis
  /czmap aurbis classic    Classic Aurbis
  /czmap fx on/off         Master dynamic effects
  /czmap clouds on/off     Both cloud layers
  /czmap tamrielclouds on/off /czmap aurbisclouds on/off
  /czmap ocean on/off      Tamriel ocean
  /czmap volcano on/off    Tamriel volcano
  /czmap lighting on/off   Tamriel simulated lighting
  /czmap stars on/off      Aurbis starfield
  /czmap meteors on/off    Aurbis meteors

CREDITS AND REFERENCES
LibAddonMenu-2.0: Seerah, sirinsidiator and contributors.
https://www.esoui.com/downloads/info7-LibAddonMenu-2.0.html
The library is required separately, not redistributed.
ESO UI API documentation/source reference: ZeniMax Online Studios,
community mirror maintained by ESOUI.
https://github.com/esoui/esoui/blob/live/ESOUIDocumentation.txt
MapTables (Drakanwulf): Tamriel map identifier reference.
https://github.com/Drakanwulf/MapTables/wiki/MapTables
ESOUI forum discussion of map texture redirection was consulted
for early feasibility; no redirection is used by the current release.
https://www.esoui.com/forums/showthread.php?t=8594
Other community projects consulted for map-modding feasibility:
- LibMapThemer (XyoDarc):
  https://www.esoui.com/downloads/info3742-LibMapThemer.html
- Accurate World Map (Thal-J, Vylaera, XyoDarc and tmp):
  https://www.esoui.com/downloads/info3377-AccurateWorldMap.html
- LFTamrielMap-ColourWash (flyingparchment):
  https://www.esoui.com/downloads/info5193-LFTamrielMap-ColourWash.html
These projects are credited as references; none is required or bundled,
and their source code and texture files are not included.

3D flight and sprite rendering references (concepts only, no copied
code or assets):
- Blender orthographic camera documentation:
  https://docs.blender.org/manual/en/4.3/render/cameras.html
- ESO Elsweyr dragons:
  https://www.elderscrollsonline.com/en-gb/updates/chapter/elsweyr
- Behind-the-scenes dragon rig and bat flight reference:
  https://www.cgw.com/Publications/CGW/2010/Volume-33-Issue-4-April-2010-/Training-Exercise.aspx

Geographic and climate references (observation only):
- Tamriel zone geography reference: https://game-maps.com/eso/tamriel-eso-world-map
- ESO Greymoor: https://www.elderscrollsonline.com/en-gb/updates/chapter/greymoor
- ESO Elsweyr patch notes: https://forums.elderscrollsonline.com/en/discussion/468599/pts-patch-notes-v5-0-0
- ESO Dragonhold: https://www.elderscrollsonline.com/en-gb/updates/dlc/dragonhold
- ESO Murkmire: https://www.elderscrollsonline.com/en-gb/updates/dlc/murkmire

Visual inspiration: satellite cartography and the general globe-view
concept of Apple Maps (Apple Inc.); no Apple software, images, logos,
map tiles or data are packaged. Scientific visual references consulted
for observation only (no source footage or pixels packaged):
- ESA / Copernicus Sentinel-2, Sun glitter reveals coastal waves:
  https://www.esa.int/articles/about-us/directorates/earth-observation-programmes/copernicus/sentinel-2/sun-glitter-reveals-coastal-waves
- NASA Earth Observatory, Crew Earth Observations, Sunglint over
  the Ocean:
  https://eol.jsc.nasa.gov/BeyondThePhotography/CrewEarthObservationsVideos/IndianOcean.htm#sunglint_iss_20160325
- NASA Scientific Visualization Studio, Mt. Etna Erupts:
  https://svs.gsfc.nasa.gov/2643/
- NOAA NESDIS, Hunga Tonga-Hunga Ha'apai eruption and cloud references:
  https://www.nesdis.noaa.gov/news/hunga-tonga-hunga-haapai-erupts-again
  https://www.nesdis.noaa.gov/our-environment/clouds/marine-stratocumulus-clouds
  https://www.nesdis.noaa.gov/about/k-12-education/atmosphere/types-of-clouds
  https://www.nesdis.noaa.gov/our-environment/clouds

ZOS REQUIRED COPYRIGHT DISCLOSURE
This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.

Additional notice: Tamriel, Nirn, Aurbis, the Elder Scrolls fictional
world and geography, and associated names and designs remain the
property of their respective rights holders. The fan artwork is
based on the game's fictional geography; it does not claim ownership
of that intellectual property. This is an independent free project
for personal, non-commercial entertainment within authorized ESO
copies, with no paid access or commercial purpose. No endorsement,
affiliation, sponsorship or official approval by ZeniMax, Apple or
any other referenced organization is implied. The package contains
no extracted game textures or third-party map imagery. Use is subject
to the ESO Add-on Terms and at the user's own risk. ZOS does not
provide support for this addon. Game/API changes may affect operation.
https://account.elderscrollsonline.com/add-on-terms

FUTURE STYLES / FEEDBACK
The theme architecture supports future selectable map styles.
Additional styles are planned; feedback and suggestions are welcome.
Please report bugs or suggest new themes in the ESOUI comments.

简体中文
CZ 超级写实地图美化是免费的非商业 ESO 界面美化插件。AI 辅助生成
Lua 代码、卫星风格美术和程序化特效，使用作者游戏截图作为地形及
布局参考。地貌是艺术化呈现，不是真实卫星数据或游戏精确高度图。
默认将泰姆瑞尔大陆与奥比斯地图替换为卫星风格，保留经典样式；
两层地图均可通过左侧下拉框独立切换。大陆含动态云带、海流、
火山灰与岩浆辉光、模拟光照和可独立关闭的艾斯维尔盘旋巨龙；
巨龙是原创虚构视觉装饰，并非实际世界首领追踪。1.2.8 同步外层
奥比斯地貌，补回四个经实机截图坐标校准的小岛。泰姆瑞尔卫星
地图的鼠标区域提示通过原生区域身份选择霓虹蓝高亮，
不修改地图交互；1.2.9 修复外层荒漠混色绿点。1.3.0 加强第一层球面大陆
地形立体光影，保留星球及背景布局；第二层用与第一层同风格的原创
预制高亮遮罩贴合卫星美术本身的海岸，不再描边原生矩形点击区域。
1.3.1 依据作者提供的原版游戏地图截图逐段描绘66条地理分隔线，
重制48个地区（35个大陆分区），内部边界沿原版可见细线对位，
海岸线按修复后的卫星贴图裁剪；遮挡或不清晰的少量线段为艺术化
连接，并非读取游戏引擎内部边界数据。107张512像素高亮贴图
直接锚定到对应原生地图图块，缩放和平移无需独立比例计算。
修复北部缺失雪山和西部两个海面异常色块，并同步受影响的海浪遮罩。
1.3.3 修复荒岩岛、伽林、高岛、奥瑞顿岛屿地貌及高亮，
修正东境、黑木和幽暗沼泽边界，并同步奥比斯和海浪遮罩。
1.3.4 补回风暴港至班古莱的内陆水道，重新描绘沿岸高亮并同步
奥比斯地貌、海岸高亮与海浪遮罩；灰色之家改为独立岛屿高亮。
1.3.5 修正巨龙飞行方向，缩小比例，新增32帧滑翔动作与
自然转弯变化；修正泰尔瓦尼半岛及北部未开放岛屿高亮。
1.3.6 取消滑翔阶段，增加独立三维造型银白巨龙，双龙持续振翅，
沿不同的平滑闭合轨迹飞越南北艾斯维尔。进一步缩小模型比例，
重制中性亮度DDS、多级纹理和透明边缘处理以减少彩色闪点。
1.3.8 移除白龙，默认恢复1.3.6原版铜龙振翅；可在设置中
切换新制作的48帧稳重飞行样式。取消1.3.7夸张折翼与变速，
两种动作共享三条平缓巡游路线。地图及其他特效保持不变。
巨龙改为原创三维翼面、龙身和尾巴动画烘焙的40张贴图，连续航向转动
与缓和翼拍滑翔切换。奥比斯含星球云层、七个星座式区域、
缓慢星空移动及流星。所有动画通过游戏公开 UI API 和本地 DDS
贴图实现，不改动游戏玩法、传送、原生坐标及标记。
依赖 LibAddonMenu-2.0（PC/Mac AddOnVersion 43 或更高），请单独安装。
设置→插件→CZ 超级写实地图美化，或输入 /czmap settings。
语言可选自动、English、简体中文，默认自动，应用设置后重载界面。
设置内可调整各项动态特效和云层透明度。/czmap status 查看诊断。
本插件仅适用于 PC/Mac 键鼠地图；其他地图样式插件可能冲突。
计划持续添加新地图风格，欢迎在 ESOUI 评论区提出建议。
本项目不隶属于 ZeniMax、Apple 或任何参考项目，不含提取的游戏
贴图、第三方卫星图像、视频或音频，无付费功能或商业用途。
相关 IP 及商标归各自权利人所有；完整官方免责声明见上文。

1.3.10: Restore individual full-resolution dragon DDS assets from 1.3.8
to avoid the large-atlas mip sampling blur seen in 1.3.9. All original
poses, flight routes, shadows, size, timing and settings are retained.
Pose controls remain resident at zero alpha, eliminating wingbeat
visibility/texture swaps. No other map art or functionality changed.
1.3.10：恢复原版独立高清巨龙贴图，避免图集模糊；采用常驻透明帧防闪，
龙原有动作、体型、轨迹、阴影和其他地图效果、功能保持不变。

1.3.11: Display one complete original bronze pose and its matching
shadow at a time, eliminating the adjacent-pose transparency overlap.
Fixed body opacity; the original sequence, cadence, size, route, all
textures and unrelated features are preserved. Position and heading
continue to update at the original full UI tick rate.
1.3.11：单帧完整显示龙体与对应阴影，消除相邻帧重影及透明度波动。

1.3.12: Dragon animation uses 120 classic poses (~74.5/s) or 192
measured poses (~69.8/s), with complete motion-aligned in-between
images. No runtime pose alpha blending, preserving the 1.3.11
anti-flicker approach. Dragon update follows client frames; actual
FPS depends on the game. Other effects keep their original clock.
1.3.12：铜龙经典120帧、稳重192帧，采用完整离线补帧，不叠加透明帧。

1.3.13: Add an optional softly brightened Aurbis space background.
Settings > Aurbis satellite > Space background switches instantly
between the original and the softer blue-gray version. Original is
the default; the choice is saved separately. Globe, constellation,
cloud, meteor, hover, Tamriel art and dragon animation are unchanged.
1.3.13：第一层奥比斯新增柔和提亮宇宙背景，原版默认保留；
设置→奥比斯卫星地图→宇宙背景，即时切换并保存选择。
星球、星座、云层、流星、高亮、第二层地图和巨龙动画均保持不变。


1.3.14: Three shared satellite continent texture styles are available in the
addon settings: Original, 4K HD - Dense forests (default), and 4K HD -
Regional vegetation. Each HD Tamriel atlas contains sixteen 1024x1024
DDS textures, aligned with the same native tile geometry. The selected
artwork is also projected onto the existing Aurbis globe, preserving the
planet silhouette, illumination, atmospheric effects and constellations.
The previous satellite textures and native Classic maps remain available.
Changing this choice does not reset hover or dynamic effects.

1.3.14：新增三款可随时切换的泰姆瑞尔卫星地图大陆贴图：原版、
4K高清·茂密森林（默认）和4K高清·分区植被。两款高清图均使用
16张1024×1024 DDS贴图，沿用原版地图锚点。第一层奥比斯星球同步
切换大陆风格，保留原有星球光照、大气、星座、地图轮廓和全部动态
特效。经典地图及此前的卫星贴图均完整保留。

The satellite-specific dropdown directly below the map style depends on
the layer: Tamriel offers the three continent textures, while Aurbis
offers the two space backgrounds. Both dropdowns are synchronized with
the addon settings; selecting the native Classic map hides the extra
dropdown completely. The Aurbis globe always follows the shared continent
texture preference selected on Tamriel or in addon settings.

两层地图左侧原有的地图样式菜单下方新增对应的卫星地图选项：
泰姆瑞尔显示三款大陆贴图，奥比斯仅显示两款宇宙背景，并与插件
设置同步。切换回经典地图时自动隐藏额外的卫星地图下拉菜单，
只保留地图样式选择；奥比斯星球仍同步泰姆瑞尔大陆贴图样式。

1.3.15: Fixed the contextual map dropdown overlap. The lower selector
is temporarily hidden while the main map-style list is expanded and
automatically restored when it closes. Renamed the Tamriel selector
"Continent" / "大陆". Terrain artwork, animations and preferences remain
unchanged.

1.3.15：修复地图样式菜单展开时被下方菜单遮挡的问题；展开时
暂时隐藏下方菜单，收起时自动恢复。泰姆瑞尔地图菜单标题改为
“大陆”；其余贴图、动画及设置保持不变。
