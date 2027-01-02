CZ Map Styles 2 / CZ 地图样式 2
Version 1.2.5 | Author: @CZminus

ABOUT
Independent cosmetic map theme for the Elder Scrolls Online PC/Mac
keyboard/mouse world map (API 101051). The Tamriel and Aurbis layers use
five independent original themes: Ink Wash with drifting clouds,
Nautical Chart (antique parchment and engraved motifs), Pixel Map,
Palette Knife (original low-saturation, textured sunset paintings), and
Stained Glass (cathedral glass, fine gold contours and celestial charts).
Stained Glass uses independently calibrated geographic-region hover masks;
individual decorative glass panes and background star patterns are not
click targets. Aurbis uses the same continent artwork at proportional scale.
Palette Knife uses independently calibrated regions and full-size native-tile
hover overlays; both layers use the same proportional continent artwork.
Pixel Map has optional drifting classic horizontal water marks and localized
pixel lava, waterfall, portal and Coldharbour water loops. Effects use
original DDS textures and stop when the pixel map is hidden or switched.
The native map pins, travel, zoom-out, dragging, and auto-navigation
remain unchanged. Ordinary keyboard map-background clicks in custom map modes
use the same painted region mask as hover. A region is mapped to a
coordinate confirmed by the native map hit-test and destination map-list
metadata, then passed to ESO's own navigation handler. For confirmed native
map-list entries, the equivalent native map selection is available as a
fallback when a tiny click region cannot be sampled. Unmapped or unavailable
regions are not redirected to another zone. Stirk and Norg-Tzel are distinct
from Eyevea; the unreleased northern island is not part of Eastmarch.
Native map names stay localized; region labels follow the illustrated
regions. The paintings and internal boundaries are artistic approximations,
not official cartographic data. Classic/satellite modes retain their
original coordinates and navigation. The Aurbis mainland and seven realm
scenes each have their own silhouettes.

INSTALLATION
Install CZMapStyles2 as its own folder under the ESO AddOns folder.
Requires LibAddonMenu-2.0 AddOnVersion 43 or later (install separately):
https://www.esoui.com/downloads/info7-LibAddonMenu-2.0.html
The original CZMapStyles is OPTIONAL; this folder does not replace it.

Standalone: Classic, Ink Wash, Nautical Chart, Pixel Map, Palette Knife and Stained Glass in the
world-map selector. Both layers of each custom style switch together. Palette Knife is the first-use and reset-to-default style. Existing explicitly chosen styles are retained.

Together with interface-compatible CZMapStyles: the same map selector offers Classic,
Satellite, Ink Wash, Nautical Chart, Pixel Map, Palette Knife and Stained Glass. Palette Knife is the default in combined mode as well. Previously selected explicit styles and the original addon's satellite preferences are retained. When any custom style is selected the legacy map
renderer and effects are suspended, without overwriting its settings.
Selecting the original Satellite or Classic style restores the legacy
renderer, and its satellite variant selector remains contextual. The
old addon's files and saved variable table are not replaced or migrated.
Each addon has its own settings panel; the new panel provides a button
to open the original satellite settings. Support is intentionally scoped
to the required renderer, selector and suspension interfaces, not a particular version number. If the realistic renderer exposes the solar-lighting integration interface, the unified Satellite selector also displays its controls. Future builds with the same interfaces can coexist without an artistic-map update. A genuinely incompatible interface is rejected safely.
If a CZMapStyles renderer with incompatible interfaces is detected, map
overrides from CZMapStyles2 are disabled to avoid overlapping renderers.
When disabling either addon, reload the UI using the normal addon menu.

COMMANDS
/czmap2 ink, /czmap2 nautical, /czmap2 pixel, /czmap2 palette, /czmap2 glass, /czmap2 classic, /czmap2 satellite (requires interface-compatible CZMapStyles),
/czmap2 settings, /czmap2 status, /czmap2 clouds on/off.
/czmap2 probe reports the region and native navigation target under the cursor.
In compatible combined mode, the original /czmap style commands also
use the unified style selector; other original commands remain available.

AI DISCLOSURE AND ART CREDITS
AI-assisted development: AI tools assisted with Lua implementation,
API research, original illustrative artwork, and code review.
Library credit: LibAddonMenu-2.0 by sirinsidiator and Seerah.
https://www.esoui.com/downloads/info7-LibAddonMenu-2.0.html
Native UI behavior reference: https://github.com/esoui/esoui/blob/live/esoui/ingame/map/worldmap.lua
Stable zone ID reference: https://www.esoui.com/forums/showthread.php?t=11396
API reference: https://kawamonkey-eso.github.io/ESOUIDocumentation/
Traditional Chinese scroll painting and Journeyer's Charts from Black
Myth: Wukong (Game Science) were artistic references; this addon does
not redistribute that game's textures, artwork files, recordings,
fonts or other extracted game content. ESO geographic layout was used
as an artistic reference. This package's standalone ink textures are
original decorative interpretations. Nautical Chart draws inspiration from
Civilization VI exploration-map cartography and traditional nautical charts;
Pixel Map draws inspiration from the visual vocabulary of Minecraft maps.
No extracted or redistributed Civilization VI or Minecraft game assets are
included. All custom styles use independent illustrated-region masks.
Palette Knife is an original AI-assisted painted interpretation inspired
by traditional palette-knife painting techniques, with no source image files
redistributed. Stained Glass is original AI-assisted artwork inspired by
traditional Gothic cathedral glazing and medieval celestial illustrations;
no reference photographs or third-party textures are redistributed. All trademarks and third-party
intellectual property belong to their respective owners.

中文说明
把 CZMapStyles2 文件夹独立放入 AddOns，不覆盖原 CZMapStyles。
必需 LibAddonMenu-2.0（43 或以上）。可单独安装，也可与已发布的
接口兼容的 CZMapStyles 同时启用。两者共存时一个地图下拉菜单提供
经典、卫星、水墨、航海、像素、刮刀油画和教堂彩玻璃；只装本插件则提供经典、水墨、航海、像素、刮刀油画和教堂彩玻璃。两层自定义地图联动，
切回原地图时原卫星设置及特效保留。原插件设置与本插件设置分别保存。首次安装和恢复默认均采用刮刀油画，保留玩家已明确选择的样式。
水墨模式仅有淡墨流云，不含瀑布或火山动态。像素风格自带横纹海浪、
岩浆、瀑布和异典传送门等动态效果，支持单独关闭。
教堂彩玻璃两层地图采用独立星轨背景，同一大陆等比显示，区域金边高亮与实际点击同步。
自定义地图空白处不跳转；高亮与普通地图点击采用同一画面区域，
并通过原生地图接口核对目标。原生传送标记、拖拽和自动导航不变。/czmap2 settings 设置，
/czmap2 status 查看兼容状态。禁用插件后按通常方式重载界面。
本插件为非商业玩家自制作品，使用 AI 辅助开发和原创美术，
不包含从《黑神话：悟空》《文明 VI》《我的世界》提取的游戏素材，不代表官方地图数据。

ZOS REQUIRED COPYRIGHT DISCLOSURE
This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.

This is an independent, free, non-commercial fan project. It is not
affiliated with or endorsed by ZeniMax, Bethesda, Game Science, Firaxis, 2K, Mojang or Microsoft.

兼容检测：不再限定写实地图的具体版本号，仅检查联合菜单、渲染器、暂停及可选昼夜光照接口。接口保持一致时无需随写实地图版本更新。接口不兼容时安全停用联合渲染，可单独启用艺术地图。
