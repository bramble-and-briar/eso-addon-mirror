CZ Hare Alerts v1.0.8 | @CZminus
================================

AI disclosure: AI assisted development, Lua coding, reference research,
illustration, animation and automated checks.

DEPENDENCY
LibAddonMenu-2.0 r43 or newer:
https://www.esoui.com/downloads/info7-LibAddonMenu.html
Install separately. CZ Companion Rapport is a separate optional add-on.

INSTALLATION (PC/Mac)
Unzip so that AddOns/CZHareAlerts/CZHareAlerts.txt exists.
Install the required library, enable the add-on, then log in or /reloadui.
Remove the experimental combined CZMedievalNotifications if still installed
to prevent duplicate overlays. Keep your SavedVariables if upgrading.

FEATURES
Six illustrated top-center HUD indicators inspired by medieval manuscript
art and the hare indicators in Kingdom Come: Deliverance II:
five animated indicators and one static horn indicator. The game retains
its standard stealth reticle and justice meter.

- White observer: player is trespassing in a restricted area.
- White investigator: native stealth is almost detected.
- Yellow startled hare: native stealth detection (a preceding stealth state
  is required to escalate from an ordinary trespass warning).
- Gold horn (static): native bounty payoff increases, excluding initialization.
- Orange swordsman: actual arrest or kill-on-sight outside ordinary trespass;
  a confirmed arrest event can escalate an ordinary trespass warning.
- Red crossed swords: combat in a supported justice context (observed justice
  guard or confirmed arrest/KOS). Ordinary PvE combat is optional, off by default.

SETTINGS
Enable/disable indicators; ordinary PvE combat; optional status labels;
scale (60–160%, default 80%); vertical position; English / Simplified Chinese /
automatic language; reference cadence or smoother red effects. The horn
is static in both cadence modes. PvP and death are excluded from automatic
alerts. Preview is available independently in the add-on settings.

COMMANDS
/czhare        Preview all six icons.
/czhare on     Enable.
/czhare off    Disable.
/czhare status Print a local diagnostic line for troubleshooting.

SCOPE
This is a visual presentation of the player's documented ESO states and
native events, not a reproduction of Kingdom Come's NPC AI or crime system.
No hidden awareness, NPC search paths, unseen enemy positions, alarm
predictions, automation, outside service, external media player, or character
actions. The visual layer uses only local DDS texture atlas cells and ESO UI
controls; no KCD2 game files are loaded.

CREDITS
Author: @CZminus. Visual inspiration and reference design: Warhorse Studios'
Kingdom Come: Deliverance II hare indicators (Jozef Pavelka / Brozef).
The shipped artwork was AI-assisted and independently illustrated and
repainted using visual references, including measured poses / motion timing.
The game and Steam sticker source texture files, video and audio are not
included. Visual reference and acknowledgement links are in COPYRIGHT.txt.
LibAddonMenu-2.0: sirinsidiator, Seerah and its contributors.
ESO public UI and API documentation: ZeniMax Online Studios / ESOUI mirrors.
No affiliation or endorsement by any referenced rights holder.

Unofficial noncommercial fan add-on. All associated trademarks and third-party
reference designs belong to their respective rights holders. Attribution is
not a statement of authorization or endorsement.

ZOS REQUIRED COPYRIGHT DISCLOSURE
This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.
