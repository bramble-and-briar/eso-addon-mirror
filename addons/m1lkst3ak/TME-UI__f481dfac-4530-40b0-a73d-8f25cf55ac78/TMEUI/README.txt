TME UI 1.0.9 — overhead Combat Effects
Automatic approximate world-space placement for player and reticle target only when the public API returns a usable position. Does not anchor to or modify engine-owned overhead health bars or top-screen target frame. Ungrouped enemy positions are normally not exposed, so enemy icons may be hidden. Optional fixed near-reticle fallback is OFF by default, and is not overhead tracking. No calibration or preview needed; actual console runtime not tested. Existing resource/action HUDs unchanged.

Previous release notes:
TME UI 1.0.8 | Trash Man Enterprises | PS5
A standalone combat interface extracted from ESO Arsenal 0.5.8.

RETAINED
- Original obsidian-and-gold dual action bars, active/inactive slot styling,
  ability durations, stack counts, cooldown shading, cost dimming and ultimate glow.
- Health, Magicka and Stamina resource meters; optional curved side meters,
  percentage / numerical display and low-resource pulse.
- Native buff and synergy prompt placement and ready-check overlap protection.
- Optional transient low-resource, crowd-control and repeated-damage alerts.
- Independent positioning/scaling, preview, reset, and native bar visibility options.

REMOVED
- Gold Standard and all economy/loot valuation tracking and HUDs.
- Dungeon Rating / Dungeon Buddy, BG Rating / ESOFantasy, Cyrodiil Mercenary.
- Inventory and personal bank replacements and their keybinds (use OnePack).
- Explorer, research, mount training, capacity reminders, encounter reports,
  career profiles and scoring. No HC, survival or progression functionality.

SETTINGS
Requires LibHarvensAddonSettings (the console library may be distributed as
LibVotans, depending on the Bethesda.net listing). In the game, open Start >
Options > Add-Ons > TME UI. Do not enable two copies of the same library.
Settings persist account-wide in TMEUISaved. This is a fresh settings file;
old Arsenal layouts are not imported. Disable ESO Arsenal / TMENexus before
activating TME UI to avoid overlapping HUDs and native control conflicts.
OnePack and standalone analytics add-ons are not dependencies.
Preview lasts 20 seconds; it does not hide native bars or relocate native prompts.

TESTED LOCALLY
Lua syntax, mocked settings registration and duplicate protection, native bar
suppression and restoration, gameplay/menu visibility, preview timeout, master
switch, native action bar option, placement/reset, ability duration and alert
visibility, deactivation cleanup. Live PS5 testing is still required.

LIVE TEST CHECKLIST
1. Load with the required library; confirm Add-Ons > TME UI appears.
2. Check action bars on both weapon bars, cooldowns, timers and ultimate glow.
3. Verify resources, curved side meters, numbers and low resource alerts.
4. Open/close Start, inventory, map and other menus; verify native UI restores.
5. Check synergy and ready-check visibility; disable relocation if necessary.
6. Change sliders, preview, reset; reload and confirm settings persist.
7. Check OnePack and other standalone addons for HUD overlaps.

NEW IN 1.0.1: MANUAL CAMERA CONTROLS
Add-Ons > TME UI > Camera provides native camera distance (0-100%,
corresponding to 0-10 engine units) and third-person FOV (35-65). Zero
distance can enter first person. Maximum third-person view sets both to
the documented maximum. This does not extend ESO's hard camera cap.
The sliders read native settings, change them only on explicit input, and
report if readback differs. No persistent override or polling; normal
controller zoom, other camera addons and game camera states remain in control.
Native camera settings are stored by ESO, not the HUD layout saved variables.
The layout reset button leaves camera alone; the library's global defaults
may restore the camera values captured when the settings panel registered.
No new dependency. On clients without readable camera settings, unavailable
controls are omitted. If a maximum-view button is present but a setting is
not supported, it applies only the supported setting.

LOCAL TESTS: Lua syntax, mocked settings registration and live readback,
maximum view, clamps, rejected writes, unsupported APIs and no writes on load.
LIVE: verify camera controls on PS5, normal controller zoom after setting,
first-person switching, zone changes and compatibility with Tamriel Unbound.

NEW IN 1.0.3: OPTIONAL ETHEREAL RESOURCE SKIN
The original v1.0.1 resource renderer is the default. Enable Use ethereal
resource skin under Resource meters for the alternate wispy bars. Both
styles support curved side meters, positioning, numbers and low-resource
pulse behavior. The new opt-in setting defaults off even after upgrading
from v1.0.2. Other settings are retained. No new dependencies.

NEW IN 1.0.4: TRUE ETHEREAL RESOURCE RENDERER
The alternate skin now uses transparent spectral beams derived from the original
HarvestAura.dds artwork. No underlying solid bar, border, or segmented track.
Blue Magicka, green Stamina, red Health; crop-based depletion and glowing tips.
Original skin remains the default. Switch with the existing ethereal toggle.
Low resource alerts now use separate title and detail labels with a visible gap.
Default Alert X=0, Y=415. Existing old default (0,-220) migrates once; custom
positions are retained. Live PS5 visual/texture validation remains required.

1.0.5: Spectral visibility fix. All custom art uses the same legacy uncompressed
32-bit BGRA DDS header and channel masks as the original HarvestAura.dds. New
asset names avoid reuse of previous texture cache keys. Explicit alpha blend
and white tint; resource controls share the original resource parent. No
change to curve geometry, normal skin, saved positions or alert defaults.
Skin-specific rendering errors restore native bars and fall back to original
on the next update. Console asset loading still requires live verification.

1.0.7: Restore the 1.0.5 resource-to-texture mapping; correct missing Magicka
arc introduced by the 1.0.6 name swap. Health and Magicka now use neutral
textures tinted by native SetColor, avoiding reliance on red/blue DDS channel
interpretation. Stamina art is unchanged. New cache keys, same DDS header,
alpha and geometry. Local Lua syntax and mocked asset routing validated;
actual PS5 rendering remains to be tested.


1.0.8: Combat Effects
- New independent read-only effects HUDs for player and hostile reticle target.
- Actual effect textures from GetUnitBuffInfo, timed effects only; red debuff
  and green buff borders, remaining seconds (tenths under 3s), stack counts,
  and optional native radial cooldown. Debuffs prioritized, soonest expiry first.
- Player/target buffs and debuffs separately configurable; debuffs on by default.
  Optional own-applied enemy debuffs only, hostile players only, combat only,
  labels, 3-12 icons per row, scale and independent X/Y placement.
- Default placement: fixed self row near the character and target row above
  the reticle. Optional native target HUD anchoring (when exposed). No access
  to hostile world positions or native overhead nameplates is assumed.
- Experimental local-player projection (off by default) uses public local-player
  world position and camera basis; adjustable height and vertical FOV. It is an
  approximate head point, not a native nameplate anchor. Unavailable/invalid
  projection falls back to fixed HUD placement. No camera settings are changed.
- Preview for 20 seconds in Combat Effects settings; sample icons/times only.
- Current-target snapshots, no stale effects kept on previous targets. No
  changes to existing resource skins, action bars, alerts, camera or native buffs.
- Errors in this module disable only this module. Optional radial rendering
  can fall back to text-only. Saved variable schema and existing settings retained.
- All Lua files syntax-checked; mock tests cover effect selection, expiry,
  cleanse, stacks, target switch/loss, friendly filter, preview, menu hiding,
  disabled shading and projection fallback. PS5 rendering and exposed effect
  coverage require live testing.

1.0.10: Settings access and player effect positioning
- Automatic player row offset raised by 30 UI units; untouched prior zero defaults migrate once. Existing nonzero custom offsets stay unchanged.
- Native settings registration supports LibAddonMenu2 (with a compatible console adapter) or LibHarvensAddonSettings. Both optional, no mandatory settings library.
- /tmeui opens independent gamepad settings, initially on My effects Y. L1/R1 select; L2/R2 change section; X increase/toggle; Square decrease; Triangle reset selected setting; Circle close. /tmeui help lists direct controls if menu cannot open. /tmeui up 20, /tmeui down 20, /tmeui y -50 set player row height; negative Y moves it higher. /tmeui targety -30 controls enemy offset separately. /tmeui resetpos restores effect positions.
- Player world projection and effect data unchanged; hostile target projection still depends on ESO exposing valid coordinates. No top-screen enemy anchor. Existing resource bar rendering unchanged.
- Local syntax checks and mocked settings registration, migration, commands, navigation and release passed; live console menu rendering not verified.

1.0.11: Cooldown Callouts: curated English ability names; distinct native warning sounds; optional game screen narration (only if already enabled and supported); text in combat alert HUD. Default on in combat. Reticle hostile player and incoming PvP events only; not global enemy tracking. Incoming non-target events may include NPCs in PvP areas; effect detection depends on game events. Settings: Cooldown Callouts. /tmeui callouts off; /tmeui voice off; /tmeui calloutpreview. No custom audio.

1.0.12: Combat-only narration (default on). Filters native Lua screen narration queue and dispatch using scoped prehooks; releases pooled narration objects; filters manager-routed chat if available. Clears existing speech when enabled and stale alert speech before a new callout. Does not change accessibility settings or replace engine functions. Disable with /tmeui narrationonly off or the Cooldown Callouts setting; normal narration then resumes. /tmeui narrationstatus reports availability. ESO Screen Narration must be enabled for speech. If required hooks cannot install, spoken callouts are suppressed in combat-only mode; warning sounds and visuals continue. Direct engine/platform narration or other add-ons that bypass the Lua manager are not guaranteed to be muted. PS5 runtime not verified.

1.0.13: Expanded PvP callout whitelist: 40 additional ability families (107 additional English name aliases). Existing categories, timing, filtering, native warning sounds, combat-only narration hooks and settings unchanged. Names are matched against combat-event or ability API names; actual PS5 event visibility varies. No change to loading screen narration.
