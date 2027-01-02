CZ Ultra-Realistic Map Overhaul / CZ 超级写实地图美化
Version 1.3.19 | Author: @CZminus (PC/NA)

ABOUT / AI DISCLOSURE
Free independent non-commercial fan-made cosmetic overhaul of the PC/Mac
keyboard/mouse ESO world map. AI-assisted Lua and original artistic assets,
procedural effects and reference research. The author's native map screenshots
were used as geographic/layout references, not as distributed textures.
The Satellite style replaces the appearance of Tamriel and Aurbis, with
Classic always available. Three original continent terrain choices and two
space backgrounds remain available. Animated ocean, clouds, volcano, stars,
meteors and decorative dragon are individually adjustable.
The maps and night settlements are artistic approximations of fictional
geography, not actual satellite data. All assets are local DDS textures.
Map pins, native coordinates, click regions, zoom, travel and gameplay are
not changed by solar lighting. The existing regional hover masks are retained.

SOLAR LIGHTING
On Satellite maps only, the left map selector includes Enable day/night cycle
(default OFF), Follow local time and Lighting time. OFF keeps the previously
released appearance. Enabling automatically starts local-clock synchronization.
Turn synchronization off to select Dawn 05–07, Morning 07–11, Noon 11–14,
Afternoon 14–17, Dusk 17–20 or Night 20–05. Manual stages remain selected
until changed. With local-clock sync enabled, the scene follows the
client's local time and manual selection is temporarily disabled.
Solar motion advances forward along the same diagonal axis on both satellite
maps. In Original light the original globe texture is completely unchanged.
Dynamic phases use an aligned high-resolution neutral globe. The original light is reconstructed with a separately generated shade layer, which fades gradually during transitions. At the Original light endpoint the original asset is shown untouched. The resident 2048px Aurbis shadow banks use 256px cells at one-minute intervals without texture changes during animation. Tamriel uses a continuous UV time lookup. Live local-clock mode samples actual seconds rather than launching repeated preset animations. Smooth sun movement is a separate Add-On Settings option, default on. Sunrise and sunset
use opposite sides; choosing an earlier manual hour advances through the
next cycle. 4K-map-space individual light emitters use stable spatial
groups rather than animated city textures. The single resident shadow
atlas uses updated UV coordinates; no timed texture-bank swaps occur.
The two satellite maps share the clock and selected phase, with a wide
moving twilight gradient and city lights based on approximately 64
geographically aligned settlements. The Settings > Solar lighting
Night city lights checkbox defaults ON and affects both map layers;
volcanic glow remains independently controlled by the volcano option.
The global dynamic-effects toggle suppresses motion while retaining the
chosen static lighting appearance. Only an active map transition requires a
per-frame update; actual frame rate depends on the client.

INSTALL / UPGRADE
Requires LibAddonMenu-2.0 (AddOnVersion 43 or later), installed separately:
https://www.esoui.com/downloads/info7-LibAddonMenu-2.0.html
Target API 101051, keyboard/mouse world map on PC/Mac.
Extract the entire CZMapStyles folder into Documents/Elder Scrolls Online/live/AddOns/
(or the Mac equivalent), replacing the existing folder; retain SavedVariables.
Enable the addon, then /reloadui or restart the client.
If using CZ Map Styles 2, use 1.2.5 or later interface-compatible release.
Version 1.2.5 detects actual integration interfaces instead of version numbers. Both addons remain
independent and can be installed separately. Other map replacements may conflict.
Settings > Add-ons > CZ Ultra-Realistic Map Overhaul or /czmap settings.
Language Auto/English/Simplified Chinese. Language changes require /reloadui.
Commands: /czmap status, /czmap satellite, /czmap classic, /czmap settings,
 /czmap citylights on/off, /czmap fx on/off, /czmap lighting on/off.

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

NIGHT LIGHT VISUAL REFERENCES
NASA Black Marble / ISS night-to-sunrise observations (visual study only):
https://science.nasa.gov/svs/black-marble-2016-regions/
https://science.nasa.gov/svs/iss-timelapse-west-coast-of-the-americas/
ESO zone and settlement positions were calibrated to the author’s native world
map screenshots and regional outlines. Population/light intensity is artistic fiction.

FUTURE STYLES / FEEDBACK
The theme architecture supports future selectable map styles.
Additional styles are planned; feedback and suggestions are welcome.
Please report bugs or suggest new themes in the ESOUI comments.


简体中文
CZ 超级写实地图美化，1.3.19，作者 @CZminus。AI 辅助开发及原创美术。
完整保留三款卫星大陆、两款宇宙背景、原版地图、原高亮区域与现有各项动效。
卫星地图左侧昼夜循环总开关默认关闭，保留原版光线。开启自动跟随现实时间，
关闭同步后可自选黎明、上午、正午、下午、黄昏和午夜。
插件设置内平滑太阳移动默认开启；关闭后手动时段直接切换。两层共用时段，手动切换时太阳光移动，城市灯光渐变。
设置 → 昼夜光照 → 开启夜间城市灯光（默认开启）；关闭不影响昼夜或火山
岩浆。地理灯光为艺术化设定，不代表真实人口或精确地理数据。
安装：完整 CZMapStyles 文件夹覆盖原文件夹，不删除 SavedVariables。
如同时使用 CZ Map Styles 2，请更新到接口兼容版本 1.2.5；只装写实地图不需要。
依赖 LibAddonMenu-2.0（43+）。插件为免费非商业同人项目，不隶属于 ZeniMax、
Apple 或任何参考项目；相关 IP、商标归各权利人所有。完整免责声明见上文。
