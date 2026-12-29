CZ Danger Alert / CZ 危字提示 1.0.6
Author: @CZminus (PC/NA)
AI-assisted development: AI helped generate the Lua code, research APIs and
create the independently drawn glyph contours and visual effects.
Free addon; no paid features, advertisements, external communications or
automated gameplay. No affiliation with ZeniMax, FromSoftware or Activision.

REQUIRED DEPENDENCY
LibAddonMenu-2.0, PC/Mac AddOnVersion 43+.
https://www.esoui.com/downloads/info7-LibAddonMenu-2.0.html
No optional libraries. PC/Mac; graphical settings use the keyboard UI.

INSTALL
Extract the CZDangerAlert folder to Documents/Elder Scrolls Online/live/AddOns/
and enable it with its required library. Replace an older addon folder but
keep SavedVariables. Reload UI as needed. /czdanger opens settings.
Existing settings are not overwritten; use the settings panel Defaults
button (X in the user's settings screenshot) to apply the new defaults.
Commands: /czdanger preview, /czdanger toggle, /czdanger status,
 /czdanger debugreset, /czdanger clear.

DEFAULTS
Enabled; automatic language (English/Simplified Chinese); dungeon-only
(outside OFF), all 16 source/attack-type toggles ON; negative effects only
OFF, nested crowd-control only ON (inactive until parent is enabled);
learning ON, play-on-impact OFF, native incoming-heavy cue OFF.
Size 180, duration 810 ms, minimum interval 650 ms, opacity 100%.
Follow own character's approximate head; height 300 cm, mount extra 110 cm,
head horizontal/vertical offsets 0/0; fallback ON, fixed offset 0/-130.

FUNCTIONALITY AND LIMITS
A normal screen-space UI overlay (2D textures) follows the estimated head
position of the local character. It samples the game's public camera
render-space and own-character world position only; no visible 3D world
markers, character/model modifications, hidden enemy/group/player tracking,
camera movement, or game settings changes. First person, projection failure,
or off-screen head can use the optional fixed-position fallback.
Head height is estimated, not a model skeleton bone. A real error in optional
camera probe disables projection until reload UI; no repeated native errors.
The pulse interpolates continuous frame-time keyframes for an instant
white-hot glyph, expanding crimson echo, circular haze, and red fade.

Advance warning uses public self-targeted ACTION_RESULT_BEGIN combat events
only; fully unavailable/instant attacks cannot be predicted. Incoming NPCs
commonly use COMBAT_UNIT_TYPE_NONE. OTHER is accepted only when a visible
matching non-player tag identifies an NPC. No PvP area or duel alerts.
Unknown rank/type has independent switches. Boss tags take priority, then
matching visible reticle target and native difficulty; not all ranks or
attack types can be identified. A named NPC casting at you in combat or
explicit weapon attack can alert in broad mode. Fully unidentified casts
are skipped until their exact ability ID has confirmed harmful evidence.

Optional negative-effect/CC filters depend on previously observed same-ID
evidence; first unfamiliar effects may not warn and actual application is
conditional on immunity, blocking, etc. Up to 1024 anonymous game ability
IDs are stored; no character/NPC/player names or player-specific combat logs.
Account-wide UI preferences and public ability-ID metadata are intentionally
shared across regions on the same game API; evidence is reset on API change.
Impact feedback (OFF) is not a prediction. Native incoming-heavy cue (OFF)
uses native combat tip ID 1 only in broad mode; it has no ability ID/rank.
It requires the player to enable ESO's native combat tips manually. The addon
does not alter this setting. The native cue never bypasses strict filters.

DIAGNOSTICS
/czdanger status: begin=received self-targeted cast-start events, pre=triggered
warnings, hit/cc/debuff=actual outcome evidence, source/unidentified/filtered/
invalid=filtered events, cooldown=rate limit, tips/heavyTips/preTip=native
cue counters, impact=optional impact animations. Position and fallback
reason, location, actual event type/slot/ability ID, listener state included.
All diagnostic counts and source IDs are session-only. No auto chat spam.
If outside is OFF, combat listeners are not active outside a dungeon.
Enable outside for a test in the open world. If native tips are OFF, the
native tip listener is not active. If raw begin events are absent or the
target/ability isn't exposed, the addon cannot invent an advance warning.

CREDITS & REFERENCES
- LibAddonMenu-2.0: Seerah, sirinsidiator and contributors.
- ESO UI / API documentation (ZeniMax Online Studios, community mirror):
  https://github.com/esoui/esoui/blob/live/ESOUIDocumentation.txt
- NPC combat source classification research: Kyzderp's Derps (Kyzeragon):
  https://www.esoui.com/downloads/info2427-KyzderpsDerps
- Native active combat tip ID research: RootBreak (Solaris Lorica):
  https://www.esoui.com/downloads/info2595-RootBreak.html
- Public PvE combat alert event research: Code's Combat Alerts (code65536):
  https://www.esoui.com/downloads/info1855-CodesCombatAlerts.html
  and CrutchAlerts (Kyzeragon):
  https://www.esoui.com/downloads/info3137-CrutchAlerts.html
- Visual inspiration: the danger-warning presentation in Sekiro: Shadows Die
  Twice (FromSoftware / Activision). Independently drawn standard "危"
  character vector outlines and procedural glow effects; no extracted
  game texture, GIF frames, font or sound. Reference reviewed:
  https://tenor.com/view/%E5%8D%B1-sekiro-%E5%8D%B1-danger-dangerous-sekiro-gif-5056224072908633413
- Thanks to the ESOUI community and Baertram's add-on review guidelines:
  https://www.esoui.com/forums/showthread.php?t=10790
All original artwork assets in this archive are DDS textures. No third-party
addon source code, external models, fonts, sounds or executables included.

Feedback: @CZminus on PC NA, or ESOUI comments.
Offline tests only for this revision; live timing, compatibility and exact
positioning need further player testing. Platform approval is not implied.

ZOS REQUIRED COPYRIGHT DISCLOSURE
This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.
