CZ COMBAT HUD / CZ 峡谷战斗面板
Version 1.2.4 | @CZminus | PC/Mac keyboard/mouse | manifest API 101051
Public API reference: Update 51 (101051), current live version at release.
Release candidate; offline verification completed. Personal portrait texture
probing and compatibility with other HUD add-ons require live testing.

AI DISCLOSURE
AI-assisted add-on. No official review, certification or affiliation.

FEATURES
* Independent original MOBA-inspired bottom-center player HUD. Works
  alongside CZ Health Bars without requiring it.
* 140 original illustrated ESO-inspired character portraits (seven base
  classes x ten playable races x two visual gender variants). Auto mode
  is default; actual player class/race/gender IDs select the corresponding
  asset. The settings offer Automatic, illustrated male, illustrated
  female, and original native white class emblem. Selection is saved
  independently per character; manual variants always retain your current
  race and class. Unknown IDs or unavailable textures fall back to the
  native class emblem. These are character archetypes, not actual player
  face renders. Only the currently requested portrait texture is loaded
  for each HUD/preview instance; the original medallion, XP arc, tabs and
  level badge remain intact.
* Experimental personal portraits: ten optional numbered 256x256 DXT5
  DDS texture slots in the otherwise empty CustomPortraits folder. Only
  these built-in local texture paths are tried through native SetTexture
  and IsTextureLoaded/GetTextureFileDimensions. A manual Refresh button
  shows a temporary on-screen native texture preview and probes them
  for up to five seconds and adds only successful candidates
  to the portrait dropdown. No disk access, directory enumeration, arbitrary
  paths, launcher, file picker, external program, upload or networking.
  The original circle mask clips a square texture automatically using
  the native control mask. Personal choices persist per character; the
  native emblem is shown if the selected texture is unavailable or
  invalid. No custom picture is bundled into these slots.
  DDS ONLY: JPG, PNG, WebP and all other formats are not supported.
  Close the client before placing/replacing files, launch ESO and refresh.
  The texture cache is outside the add-on's control; /reloadui may not
  suffice. See the CZ Combat HUD ESOUI description for free optional
  image conversion tools/instructions. GIMP is a separate free editor:
  https://www.gimp.org/downloads/
  https://docs.gimp.org/3.2/en/file-dds-export.html
  Conversion is done manually outside the game; the tool is not included
  or invoked by this add-on. The live behavior of experimental probing
  and the optional mask requires testing.

* Two columns of three live stats to the left of the circular portrait:
  weapon damage, spell damage, physical resistance, spell resistance,
  critical chance (higher of the native weapon/spell critical ratings
  converted by GetCriticalStrikeChance, matching the character sheet),
  and total displayed critical damage (native advanced critical-damage
  bonus plus the universal base 50%). Stats refresh at about 100ms.
  The total is not a target-specific effective capped value; buffs and
  conditional modifiers not exposed in the character sheet are not guessed.
  /czhud stats prints both input crit probabilities and damage bonus for
  comparison with the Character panel.
* Refined connected dark-emerald/blue and bronze beveled plates, fine
  etched accents and dark jade enamel materials inspired by the supplied
  current-season MOBA HUD screenshot. Native-vector combat glyphs,
  sculpted original circular ESO portrait medallion with a bright-to-
  dark brass gradient, faceted clasp and trim, CP badge, two contiguous
  curved clickable luminous-center stat-page fan tabs, and raised purple
  glass XP arc with 512px antialiased tiles across four 2048px DDS sheets.
  High-resolution bronze slot bezels and joined folded metal seam leave
  intentional gaps between XP and passive slot and between resource bars
  and inventory (native-vector fallback). Rounded portrait crown has
  only inset engraving, no protruding clasp. Its experience channel
  uses closed bevelled bronze end fittings and the central panel shoulder
  extends underneath the arc, continuing the top rail diagonally into the
  circular frame rather than leaving an isolated gap. Compact curved stat-page
  buttons and reserved number columns prevent overlap; longer values
  use the smaller native font. Every resource bar has original thin
  bronze terminal covers outside the exact resource fill. Skills sit
  over three resource bars; six selected gear slots, two weapons and gold
  occupy the right plate. Default anchor is flush to bottom center.
  Portraits are original ESO-inspired archetypes, not actual player-face
  renders or League champion assets.
* Page 1: original six combat stats. Page 2: live physical penetration,
  spell penetration, health/magicka/stamina combat recovery (native
  character-sheet values), and critical resistance. Press ESO's native
  cursor-mode key (period by default), click the two fan tabs; click
  gold to invoke the native inventory category. No input simulation,
  protected combat calls or weapon swapping. /czhud page1 or page2
  also selects the page. These hit regions are only mouse-enabled in
  the ordinary cursor HUD scene; no mouse interception during mouselook.
* Passive-style GCD monitor displays actual remaining native global
  cooldown, including decimal seconds, in an original stopwatch icon;
  it does not force a 0.8s timer.
  Five assigned abilities, ultimate, actual keyboard binds, and quickslot;
  the eight skill/utility labels can each be overridden with short text
  or digits in settings. Leave blank (default) to follow actual native
  binding, or use Restore actual key labels. Display-only, never writes
  a binding. Long labels are safely fitted to their own slot.
  companion ultimate in the extra summoner-style slot, using ESO native
  COMMAND_PET binding and reported companion Ultimate resource.
* Native radial cooldown animation (33ms active snapshot plus native
  smooth sweep). Only actual individual cooldowns or native reported
  active-effect durations appear on skill icons; GCD is isolated to the
  passive slot. True cooldown takes priority if both are reported.
  Active-effect sweep uses a subtler tint; no invented duration.
* Actual timed player buffs and debuffs are shown directly above the
  skills, with countdowns and stacks; red border for debuffs. Optional
  permanent effects. Up to 36 icons with an overflow-count label.
  Target effects are not modified.
* Pixel-rounded native Backdrop edges replace the problematic smoothed
  outer polygons. Original optional DXT5 jade/enamel panels, health,
  Magicka and Stamina glass textures, rounded medallions, expanded
  high-resolution progress arc, metallic angled panel shoulders and
  separate weapon extension enhance the native geometry. Every material has a visible native
  fallback if its DDS is unavailable or fails to load; no structural
  visibility relies on DDS. Native coin icon retains its original fallback.
* Independently toggleable resource animation: a periodic, original
  flowing-light material moves continuously across all actual filled
  resources. If unavailable, a clipped native soft sweep replaces it.
  Loss trails fade over 420ms and recovery glints over 300ms.
  The lightweight 16ms visual-only pass updates flow and fading overlays;
  native values are sampled every 33ms. Shield/Trauma are immediately
  rendered over the real fill, and changes of maximum/scale reset trails.
* Skill icons show the actual native I-IV ability rank as four spherical shaded gold orbs
  when available (not League skill points); optional. Native individual
  cooldowns and effect durations use right-corner timers, durations over
  one minute formatted as minutes:seconds. GCD remains only in passive slot.
* Three right-aligned live recovery numbers independently toggleable.
  Values are the native character-sheet combat recovery stats divided by
  two to express the standard per-second average, NOT a measurement of
  actual resource gains during blocking, sprinting, suppression or other
  mechanics. Never invent recovery for unavailable stats.
  Optional original DDS artwork may need a complete game restart to
  appear after an initial install; the native fallback works without it.
* Actual slot usability and active effect durations where reported.
  Light blue overlay and droplet if Magicka is insufficient; pale yellow
  overlay and droplet if Stamina is insufficient. Compare native slot
  costs against live resources even when IsSlotUsable reports true.
  Read the current chained ability and confirmed cost-mechanic bitmask,
  using the same public APIs as native ESO ability tooltips; exclude wrong
  resource types even if a slot returns a positive scalar for them. Only
  on native cost failure with unavailable matching slot cost, query the
  declared ability cost. Unknown mechanics never receive guessed tints.
  The overlay sits above the cooldown so it remains visible. Player
  ultimate icon alone is grayscale when points are insufficient (normal
  brass bezel unchanged). With the optional liquid-charge effect (default
  on), its actual native ability artwork rises in full color from the
  bottom over the gray image. A small oscillating liquid surface follows
  the exact known current points / slot cost. A fine ice-blue waterline
  and two subdued internal cyan-blue refraction bands distinguish the
  gray and colored areas, without tinting the rest of the skill icon.
  The liquid surface is sampled on the 16ms visual animation update
  (approximately 60 FPS when the game permits); unchanged dimensions,
  visibility and subtly quantized reflection color are cached.
  Cosmetic gain easing lasts
  up to 150ms; spending, changing bars/cost, zero and full charge reset
  immediately. The wave stays inside the icon, below actual cooldown
  graphics; it requires no additional textures or libraries and is
  independent of the numeric point and resource-flow switches. At full
  charge the wave disappears and the icon has an original clockwise, softly luminous gold border only when the native known
  ultimate cost is met and the slot is usable (not on a real cooldown).
  The ready border stays independent of the resource-flow setting, with
  a native moving highlight fallback. The companion ultimate uses the same independent liquid charge
  and ready border, driven by its own native current points and cost.
  Ultimate point numbers and mini
  meters, including companion, are hidden by default and may be enabled
  independently in custom settings. The native ESO setting is untouched.
  No new actions, resource predictions,
  or fake proc readiness.
* Health, Magicka and Stamina bars, with an additional 5 logical units
  of vertical plate height and a clear lower metal rail under Stamina.
  Matching side plates and seam keep their alignment. The left stats
  plate has a fine continuous graduated brass outline; the center/gear
  join ends in a narrow inset tip rather than wide lower flanges. The gold plate
  is centered and inset from the small gear panel, with its click region
  aligned; the separate weapon panel uses equal top/middle/bottom gaps.
  White damage shield, gray healing
  absorption and optional fine red outline. Independent native effect cache.
* Six user-selectable nonweapon equipment display slots (2 rows of 3).
  Choose equipped armor/jewelry position or empty independently. Current
  main/off hand occupy separate ward/recall-style positions at far right;
  pair swap changes the visible weapon icons. In a two-handed configuration
  the unused offhand slot stays empty. Carried gold appears below.
* Equipment native cooldown where GetItemCooldownInfo actually reports
  it. Optional set internal cooldown timers from exact configured own
  proc ability IDs and explicit durations. No universal native ICD API;
  no invented countdown on unsupported sets. Same set ID shares its
  confirmed/configured timer across displayed armor/jewelry pieces.
* EN/ZH, theme selector, scale/opacity/offsets, live configuration preview,
  independent display toggles. The main enable switch controls replacement
  automatically. Disable or choose classic to restore original UI.
  Gamepad mode hides the custom HUD.
* No cast automation, protected calls, input simulation, data broadcast,
  enemy position or hidden enemy data, external network/file IO or edits
  to game files. Native input, targeting, bar swap and assignment unchanged.

SET COOLDOWN RULES
Default: show native equipped-item cooldown if actually available. ESO
does not expose a universal direct internal-set cooldown getter, so
unknown sets show no estimated cooldown. Configure the precise trigger
for a known set in Settings > "Custom set cooldown rules". Each line:
  setID,procAbilityID,seconds,effect
  setID,procAbilityID,seconds,damage
These are field names, not literal values. Example FORMAT ONLY:
  123,456,5,effect
The example contains made-up IDs; it is intentionally not a preset.
* "effect": exact player-cast effect gained on the player.
* "damage": exact player-origin direct damage/heal result; not DOT/HOT ticks.
Use only a uniquely identifiable proc ability ID and the real cooldown
duration from the current tooltip/verified rule. Not all effects expose
a unique trigger, and variable cooldowns or stack mechanics must not be
represented as fixed timers without separate support.
Rules match the set ID from the presently selected equipped item only.
Duplicate triggers while counting down do not reset the timer. Native
event filters limit configured rules to exact IDs and local player source.
Cooldowns reset on deactivation/activation and rule edits.
Commands: /czhud sets reports currently worn armor/jewelry set IDs; 
/czhud procdebug prints a bounded 15-second, deduplicated list of the
player's own gained-effect / direct-result ability IDs, no target names,
only on explicit command. The debug tool does not calculate cooldowns.
No other add-on databases are copied or bundled. Additional set presets
need game validation; provide the exact equipped set and trigger details
to the author for future presets.

REQUIRED LIBRARY
LibAddonMenu-2.0 (PC/Mac AddOnVersion 43 or later), installed separately:
https://www.esoui.com/downloads/info7-LibAddonMenu-2.0.html
No additional libraries. No library source bundled.

INSTALL / RESTORE
Extract CZCombatHUD into Documents/Elder Scrolls Online/live/AddOns,
install the required library, then /reloadui or restart for a new install.
Settings > Add-Ons > CZ Combat HUD. /czhud opens settings; /czhud toggle
enables/disables the custom overlay; /czhud restore restores original ESO
native visuals by disabling the panel; /czhud status shows state.
With the panel enabled in ordinary keyboard gameplay, the native action
bar and player resource-bar scene fragments are hidden using an add-on
specific hide reason, not alpha overrides. Only the player's native
buff container is additionally hidden; target effects remain untouched.
During death or reincarnation, the entire custom bottom HUD including
its buff row is hidden immediately, even if the normal HUD scene remains
active. Native replacement remains in effect in ordinary keyboard gameplay
to avoid a duplicate stock HUD under a death overlay. The panel returns
automatically when alive; other scene/setting restoration rules still apply.
No dependency on any death-screen add-on.
There is no separate hide switch. Disable the panel, select ESO classic,
or run /czhud restore to automatically return to native HUD. The keyboard
loot scene retains the custom HUD while searching and taking items; loot
controls and bindings remain native. Other menus,
loading, special action bars, gamepad, and a failed update also restore
native controls. Other fragment hide reasons are preserved. No game
settings and no keybindings are changed. This version uses engine geometry
so /reloadui after normal installation should suffice.
Only stat-page tabs and gold have click actions in the native cursor HUD
scene; no skill or gear casting buttons. Native tooltips, mouse casting,
protected actions and all special proc cues remain the responsibility of ESO.
If another overlay overlaps this one, adjust offset or scale. The preview
reads actual player data at refresh time; the external preview illustrates
the simulated layout and example icons/cooldowns only.

CREDITS / DESIGN & RIGHTS
Independent original MOBA-inspired HUD paying homage to League of Legends
(Riot Games), particularly its class/portrait placement, small combat-stat
glyphs, item grid, purple XP gauge, and spell-cooldown visual language.
No Riot textures, champion art, fonts, logos, screenshots, videos, audio,
effects or source code are copied or bundled. Any illustrative preview is labeled as such. Runtime ESO icons and fonts are
requested through public APIs without extracting assets.
Original Lua, native geometry, attribute glyphs, material DDS textures,
stopwatch icon, badge, XP arc and 140 illustrated portraits created by
@CZminus with AI assistance. The portraits are independently generated
fantasy fan art, not extracted ESO art or screenshots. See PORTRAIT_CREDIT.txt. No third-party cooldown database.
LibAddonMenu-2.0: Seerah, sirinsidiator and contributors.
https://github.com/sirinsidiator/ESO-LibAddonMenu
Public native source/API documentation consulted:
https://github.com/esoui/esoui/blob/live/ESOUIDocumentation.txt
https://github.com/esoui/esoui/blob/live/esoui/ingame/stats/keyboard/zo_statentry_keyboard.lua
https://github.com/esoui/esoui/blob/live/esoui/ingame/actionbar/actionbar.lua
https://github.com/esoui/esoui/blob/live/esoui/ingame/actionbar/actionbutton.lua
https://github.com/esoui/esoui/blob/live/esoui/ingame/mainmenu/keyboard/zo_mainmenu_keyboard.lua
https://github.com/esoui/esoui/blob/live/esoui/ingame/scenes/keyboard/keyboardingamescenes.lua
https://github.com/esoui/esoui/blob/live/esoui/libraries/zo_scene/zo_scenefragmenttemplates.lua
https://github.com/esoui/esoui/blob/live/esoui/ingame/playerattributebars/playerattributebars.xml
https://github.com/esoui/esoui/blob/live/esoui/ingame/unitattributevisualizer/modules/powershield.lua
https://github.com/esoui/esoui/blob/live/esoui/ingame/playerprogressbar/playerprogressbar.lua
Visual reference only (no media copied): user-provided current-season
LoL HUD screenshot, 2026 gameplay Darius video listing at
https://www.youtube.com/watch?v=DQSrM3U-Uh0
and Riot UI rendering discussion at
https://www.riotgames.com/en/news/trip-down-lol-graphics-pipeline
Existing Srendarr and Cooldowns were reviewed for set ICD limitations;
no code or databases copied, no dependency on either.

COPYRIGHT / DISCLAIMER
This independently developed, free, non-commercial fan project is intended
for entertainment. It is not created by, sponsored by, endorsed by or
affiliated with Riot Games, League of Legends, ZeniMax Online Studios,
Bethesda or their affiliates. League of Legends and all related names and
marks belong to Riot Games and/or their respective rights holders.
The Elder Scrolls Online and related names and marks belong to their
respective rights holders. No license to third-party intellectual property
is claimed or granted. All respective rights are reserved.
This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.
Subject to ESO Add-on Terms:
https://account.elderscrollsonline.com/add-on-terms
ESOUI upload guidelines:
https://www.esoui.com/forums/showthread.php?t=10790
https://www.esoui.com/forums/showthread.php?t=9865
PC-only manifest guidance: https://www.esoui.com/forums/showthread.php?p=51419
This is not a certification of compliance or compatibility.
Riot fan-project policy reference (no Riot assets, branding or license claim):
https://www.riotgames.com/en/legal
ESOUI upload rules: https://www.esoui.com/forums/showthread.php?t=11

DISCLAIMER AND LIMITATIONS
This project is provided as-is, free of charge, for entertainment and
non-commercial homage to familiar MOBA interface design. No warranty is
made as to accuracy, availability, performance, compatibility or freedom
from defects. To the extent permitted by applicable law, the developer is
not responsible for damage or losses arising from use, including conflicts
with other add-ons or updates to the game. Nothing here excludes liability
that cannot lawfully be excluded. ZOS may change or disable its API.
Disable conflicting add-ons, back up settings and personal DDS images,
and restore the native interface before asking official game support.
Users are responsible for their own local images, including rights and
appropriate content. No personal images are transmitted, published,
collected or shared by CZ Combat HUD. The optional converter is separate,
not required, not part of the add-on ZIP, and is never called by the add-on.
This disclaimer does not grant rights to third-party IP or constitute
permission or certification from rights holders or ESOUI.


简体中文 / CHINESE GUIDE
CZ Combat HUD 是免费、非商业的独立原创 MOBA 风格 ESO 底部玩家面板，出于
娱乐与致敬而制作。不是官方插件，不提取或捆绑 Riot 游戏素材；头像为原创
ESO 世界观风格角色艺术，并非玩家实际角色截图。AI 辅助开发。
需要单独安装 LibAddonMenu-2.0（AddOnVersion >= 43），不内置库。
安装目录：文档/Elder Scrolls Online/live/AddOns/CZCombatHUD。
第一次安装或替换贴图时建议完整重启 ESO，设置→插件→CZ Combat HUD。
- 140张原创肖像：7职业×10种族×男女，自动匹配，也可手选男女或原生徽记，
  每角色独立保存。紫色经验弧及圆形等级/CP牌、1/2属性切换、金属边框。
- 自定义头像实验功能：插件内 CustomPortraits 仅有10个固定DDS槽位。
  只支持256×256 DXT5/BC3 DDS，不支持JPG、PNG、WebP或其他格式。
  使用ESOUI简介中免费可选转换工具在游戏外处理图片，不调用外部程序。
  关闭游戏后放入 Portrait01.dds 至 Portrait10.dds，启动并刷新自定义头像。
  只显示成功加载且尺寸正确的候选；原生圆形遮罩；无效时回退原生徽记。
  新图片未显示请重启游戏再刷新，游戏贴图缓存可能不会被 /reloadui 清除。
  用户自行负责图片版权、内容规范；不会上传、分享、扫描磁盘或访问网络。
- 第一页实际武伤/法伤、物抗/法抗、较高的原生暴击率和总暴伤；
  第二页物穿/法穿、生命/魔力/耐力恢复、暴击抗性。鼠标模式点击1/2切换。
- 五个技能、终极技、快捷栏、盟友终极技；真实独立CD或原生持续时间，
  被动秒表仅显示原生GCD；实际I–IV技能等级金色圆点，键位显示可自定义。
- 玩家及同伴终极技灰阶底图上的独立动态彩色液面、流动水蓝折射光及满充能就绪金边；
  魔力不足蓝色水滴，耐力不足淡黄水滴，真实消耗类型分别识别。
- 流动生命/魔力/耐力条、受伤残影、恢复亮边、白盾、灰色重创盾可选红框；
  右侧恢复数值为原生战斗恢复/2，不预测实战资源。动画16ms目标更新，
  实际流畅度取决于游戏帧率。
- 自身Buff/减益显示在技能栏上方，真实持续时间、层数及可选永久效果；
  不修改目标Buff。6个自选装备格和当前主/副手武器，金币点击打开背包。
  原生装备CD可用时显示；套装内置CD需要明确真实触发ID及规则，不猜测。
- 设置预览、中英双语、缩放、透明度、位置与独立功能开关；启用时替代
  普通键鼠原生底栏，关闭/经典主题或 /czhud restore 恢复；死亡隐藏，
  复活后恢复，搜刮/拾取窗口保持自定义底栏，原生拾取操作不变；其他菜单、
  手柄与特殊技能栏恢复原生。其他插件可能冲突。
无战斗自动化、无修改按键、无敌人追踪、无游戏数据上传。按原生API读取。
版权归相应权利人，本项目无官方关联；软件按现状提供，在法律允许范围内
不保证所有设备及游戏版本均兼容。用户需遵守游戏条款，备份自定义图片。
自定义头像实验功能及跨插件兼容性需实机验证。更新日志单独提供。
