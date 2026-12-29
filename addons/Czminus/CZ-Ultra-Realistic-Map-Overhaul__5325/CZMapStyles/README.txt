CZ Ultra-Realistic Map Overhaul / CZ 超级写实地图美化
Version 1.2.6 | Author: @CZminus (PC/NA)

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

Tamriel features evolving cloud bands and flowing sea, subtle lava
glow and volcanic ash, and a gentle simulated day/night lighting
cycle. Aurbis features a spherical depiction of Nirn with projected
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
individually adjustable. Both maps default to Satellite and effects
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
火山灰与岩浆辉光、模拟光照；奥比斯含星球云层、七个星座式区域、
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
