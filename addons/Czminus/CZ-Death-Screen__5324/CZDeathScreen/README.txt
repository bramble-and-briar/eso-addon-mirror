CZ Death Screen 1.1.1 | CZ 死亡动画
Developer: @CZminus (PC/NA)

AI DISCLOSURE
AI was used to generate Lua code, design original visual assets and animations,
and create offline validation tests. The textures are independently composed.

VISUAL INSPIRATION & DISCLAIMER
Free, noncommercial, independent entertainment UI tribute inspired by:
Grand Theft Auto V (Rockstar Games / Take-Two Interactive);
Sekiro: Shadows Die Twice (FromSoftware / Activision);
Dark Souls (FromSoftware / Bandai Namco Entertainment);
Cyberpunk 2077 (CD PROJEKT RED);
Hades (Supergiant Games); Undertale (Toby Fox).
No source-game textures, game fonts, logos, screenshots, code, videos or
audio files are included. All names and intellectual property remain with
their respective owners. Not affiliated with or endorsed by those rights
holders or ZeniMax. No infringement is intended; a disclaimer does not
grant permission from third-party rights holders.

REQUIRED
LibAddonMenu-2.0 AddOnVersion >=43 (PC/Mac).
https://www.esoui.com/downloads/info7-LibAddonMenu-2.0.html
Thanks to Seerah, sirinsidiator and contributors.

INSTALLATION
Extract CZDeathScreen into Documents/Elder Scrolls Online/live/AddOns.
Enable the addon and library. Open Settings > Addons > CZ Death Screen,
or type /czdeath.

SIX BUILT-IN THEMES
- GTA V-inspired: original red WASTED, translucent perspective ribbon,
  gray overlay and dark vignette; unchanged from 1.0.2. Default.
- Sekiro-inspired: original ink-brush death character, pale caption,
  sweeping crimson ink and soft halo.
- Dark Souls-inspired: slowly appearing crimson serif YOU DIED,
  charcoal ribbon and subtle ash.
- Cyberpunk-inspired: angular FLATLINED, digital HUD panel, red/cyan
  interference, scan strip and restrained glitch offsets.
- Hades-inspired: ornamental THERE IS NO ESCAPE, sweeping underworld
  vortex and drifting embers.
- Undertale-inspired: original pixel heart forms, splits and breaks
  into fragments, then reveals original pixel GAME OVER lettering.
All six use original 2D UI artwork and adjustable animation settings.

LOCATION FILTERS
By default automatic death animation AND optional death sound are disabled
in dungeons, trials, arenas (including Infinite Archive), and PvP
(battlegrounds, Cyrodiil, Imperial City and duels). Independently opt into
PvE instances and PvP in settings. The PvP preference takes priority in
PvP zones. Checks use the game's public location/duel/raid flags and
known arena zone IDs as an additional fallback. Normal overland deaths
remain enabled. A deliberate settings preview or audition is still usable.
Actual availability of the contextual revival controls is determined by ESO.

SOUND
Eight selectable native ESO UI cues, off by default. Enable death sound,
select a cue and use the audition button. An eligible confirmed local death
plays one cue via the public PlaySound API. No added music or audio assets.
Visual previews are silent. Native UI sound volume is used.

DEATH LIFECYCLE & PERFORMANCE
The UI overlay plays only for one's own confirmed death, then remains until
confirmed resurrection. Ordinary revive-here, wayshrine, death recap and
other contextual ESO controls keep their native keybinds and availability.
A reload while already dead restores the settled UI without replaying
sound or animation. The short intro is sampled at the client render FPS;
the active update is removed on settling, death UI exit, or player
deactivation. A timed manual preview fades and restores the real death
screen if applicable. No idle polling, combat data collection, external
communications, native control modification, camera changes or time scaling.
Preferences are account-wide per megaserver.

The overlay only simulates a dark or gray screen using a UI layer, not
actual world desaturation or rendering filters. No native interactions
are simulated or automated. The low-priority real-death overlay does not
capture user input; the preview sits above settings only when requested.
All visuals can be previewed and adjusted. Offline mock and visual
composition checks are not live-client verification.

COMMANDS
/czdeath         Open settings
/czdeath preview  Preview selected animation (silent)
/czdeath sound   Audition selected native sound (if enabled)
/czdeath hide    Immediately hide the overlay
/czdeath toggle  Toggle automatic death animation
/czdeath status  Display local diagnostic state

STYLE EXTENSION (for future addon development)
Styles.lua is a local internal registry. Register bundled descriptors before
Settings/Main load; give a unique ID, localized names, layer textures and
colors, layout, optional additional sprites, duration factor and a pure
animation sampler. The extras pool is reused and hidden across theme
switches. Unknown saved style IDs fall back to GTA V-inspired WASTED.
No external code or assets are loaded.

CREDITS AND REFERENCES
Geometric lettering and artwork are original; generic DejaVu Serif and
Cormorant Garamond Bold typefaces were rasterized where noted in ART_CREDIT.
No font file is shipped. ESO API documentation (API 101051):
https://github.com/esoui/esoui/blob/live/ESOUIDocumentation.txt
Native death events:
https://github.com/esoui/esoui/blob/live/esoui/ingame/death/death.lua
Native UI sound IDs:
https://github.com/esoui/esoui/blob/live/esoui/libraries/globals/soundids.lua
ESOUI rules:
https://www.esoui.com/forums/showthread.php?t=10790
https://www.esoui.com/forums/showthread.php?t=9865
ZOS Add-on Terms:
https://account.elderscrollsonline.com/add-on-terms
Existing UI-only death effect precedent: Randwache by Torfason
https://www.esoui.com/downloads/info4842-Randwache.html
Consulted for feasibility, no code or artwork reused.
Visual references (inspiration only): GTA V, Sekiro, Dark Souls, Cyberpunk
2077, Hades and Undertale. No source-game asset or recording is shipped.

简体中文
六种原创死亡 UI 风格，默认 GTA5。仅玩家本人确认死亡后播放，
持续至复活；不改动游戏速度、镜头、渲染或原生复活操作。
默认在副本、试炼、竞技场、无限档案馆及 PvP / 决斗中禁用，
可在设置中分别允许 PvE 实例和 PvP。可选八种原生死亡音效，
默认关闭，可试听。每种风格都支持手动预览。
/czdeath 打开设置，/czdeath preview 预览。

ZOS REQUIRED COPYRIGHT DISCLOSURE
This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.
