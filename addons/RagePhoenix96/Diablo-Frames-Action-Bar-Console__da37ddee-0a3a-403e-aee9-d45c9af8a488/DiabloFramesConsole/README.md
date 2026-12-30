# Diablo Frames Console 0.1.8

Unofficial gamepad adaptation using the original Diablo Frames artwork.
This remains an in-game test prototype. Offline tests do not establish console
compatibility, rendering, or the absence of UI-security errors.

## Changes In 0.1.8

- Keeps the frame, resource orbs, skills and saved positions while riding.
  The green meter and percentage show mount stamina, not player stamina.
  If ESO has no usable data, the label reads MOUNTED and the line is hidden.
- Dismounting restores the active bar label and orange ultimate meter.
  No settings reset or extra add-on is required.

## Changes In 0.1.7

- Keeps ESO's native mount stamina while riding. Restores the Diablo HUD
  after dismounting even if the event arrives early or is missed.
- Rechecks the action bar after dismount to catch late native layout changes.
  Existing position, HUD size and timer settings are preserved.

## Changes In 0.1.6

- Restores undersized active skill, ultimate and quickslot icons after travel.
  Checks again after loading to catch late changes to the native action bar.
  Skips skills while their weapon-swap or button animations are running.
- No reset is needed. The chosen size, position and inactive row are preserved.

## Changes In 0.1.5

- Both rows fit inside the bottom and top trim by default. The companion
  ultimate lines up with the inactive row, with its prompts to either side.
- The quickslot and skill prompts line up with the ultimate prompts. Native
  changes to ultimate power and quickslots trigger prompt realignment.
- No settings reset is required. Existing size and movement settings are
  preserved. Reset Action Bar Position returns the HUD to bottom center.

## Controls

Requires LibHarvensAddonSettings 2.0.8 or later, as in 0.1.3. Open the main
menu > Add-Ons > Diablo Frames Console. Fancy Action Bar is not required.

- Both rows share skill centers inside the frame, with space for controller
  prompts between them. Quickslot and ultimate flank the five active skills.
- Show Inactive Bar Timers is on by default. Countdown labels show time left
  on effects reported by ESO for the other weapon bar, including its ultimate.
  The final three seconds are amber. No time is guessed for unreported effects.
  These are not global cooldowns or a full Fancy Action Bar effect tracker.
- Under Action Bar Position, adjust Action Bar Horizontal Offset and Action
  Bar Height From Bottom in 5 px steps. Zero centers the frame at the bottom.
  The artwork, orbs, prompts and both rows move together. Screen bounds limit
  travel; Compact allows more horizontal travel on narrow displays.
- Reset Action Bar Position recenters just the frame and its contents.
  The buff and synergy settings are preserved. When their movement is enabled,
  these elements follow the HUD height and keep their own offsets.

## HUD

- Original Forsion demon/angel, gothic frame, red health orb, and split
  magicka/stamina orb textures.
- ESO's native active skill buttons, controller bindings, durations,
  cooldowns, ultimate, quickslot, and companion ultimate controls.
- Full-color active skills and a display-only inactive-bar preview.
- Three size presets: Compact, Standard, and Large.
- Event-driven resources and layout updates. One 150 ms refresh runs only
  while the inactive row has an effect to count down and is visible.
- ESO's own duplicate back-bar icons are made transparent while the custom
  row is in use. Disabling the row restores their original opacity.
- On foot, the orange line displays ultimate readiness. While riding, the
  line displays mount stamina and uses the existing 500 ms dismount check
  to catch late power data.

## Client Acceptance Testing

1. Install Diablo Frames Console and the required settings library. Initially
   disable original DiabloFrames, DiabloOrbs, Fancy Action Bar, and other
   action-bar movers to avoid competing anchors.
2. Use gamepad preferred mode. Open main menu > Add-Ons > Diablo Frames Console.
3. Before moving anything, check the lower trim, companion ultimate and
   shoulder keys at both empty and full ultimate. Check all size presets,
   horizontal and height sliders, controller prompts,
   position resets and Restore All Defaults. Confirm buff and synergy positions.
4. Cast a timed effect and swap bars. Check that its countdown follows the
   correct slot, expires cleanly, and can be disabled without hiding the icons.
5. Check active skills, ultimate, quickslot, companion ultimate, bar swaps,
   special bars, death, resurrection, mounts, werewolf, and scene transitions.
6. Check resizing and disabling. Native control positions should return.
7. Travel between zones repeatedly with each HUD size. Compare icons with
   the frame before travel, two seconds after arrival and after a weapon swap.
   Mount, sprint and recover. Check that the Diablo HUD stays in place,
   the green line tracks mount stamina and the orbs track player resources.
   Ride through a zone change and dismount. Confirm the orange ultimate meter
   returns without a UI reload. Repeat with rapid remounts and a combat dismount.
8. Test in combat and record any complete Lua error, including source location.

Optional chat commands: /dfc, /dfc on, /dfc off, and /dfc reset.
Keyboard mode intentionally retains the native HUD.

## Xbox Distribution

Xbox cannot directly install this ZIP. It uses ESO's Bethesda.net console addon
upload and distribution workflow. The package contains one .addon manifest,
declaring API versions 101051 and 101052. The pinned reference is 101051.

Disable the addon through the addon manager if an error prevents its settings
from opening.

## Offline Validation

- Lua 5.1 syntax checks using luaparse and simulated execution using Fengari.
- Simulated checks for row alignment, controller clearance, effect countdowns,
  bar swaps, shared settings, position resets, bounds and native restoration.
- Settings registration tested with actual functions from the inspected
  LibHarvensAddonSettings source.
- Single-manifest, resource-path, DDS header, and mipmap-length checks.
- Automated checks reject personal names in release metadata.

The test harness does not reproduce ESO's engine trust/security system or
live console rendering. Existing artwork previews are mockups, not client tests.

## Credits And License

Original Diablo Frames: BulDeZir (code), Forsion (art/textures).
Console adaptation: Console Adaptation Contributors.
Original source: https://www.esoui.com/downloads/info3051-DiabloFrames.html
Repository: https://gitlab.com/teso-addons/diablo-frames
Original source commit: b7e89ac42d232896f7ee4b0c5f063bf34e6db2ea

Selected original textures are unchanged. GPL-3.0-or-later; the included LICENSE
applies. Preserve original credits and license in further distributions.

ESO UI reference: https://github.com/esoui/esoui
Reference commit: 6639eb2adecc0480557d9068579319919a0c3fe6 (API 101051).
Settings library: https://www.esoui.com/downloads/info584-HarvensAddonSettings.html
Library source: https://github.com/Baertram/ESO-LibHarvensAddonSettings
ZOS manifest guidance: https://cdn.esoui.com/forums/showthread.php?p=51005#post51005

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc.
or its affiliates. The Elder Scrolls and related logos are registered trademarks
or trademarks of ZeniMax Media Inc. in the United States and/or other countries.
All rights reserved.
