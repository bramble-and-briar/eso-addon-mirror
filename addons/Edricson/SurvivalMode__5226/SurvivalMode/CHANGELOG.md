# Survival Mode - changelog

## 1.0.2
- New option "Hide all bars in combat" (Settings > Status bars). The bars come back when combat ends.

## 1.0.1
- Items-held bar: background removed; new icon view; the sickness bar is gone (see 1.0.0 notes below).

## 1.0.0
First release under the new name (formerly "Realistic Needs and Diseases"). Author: Edricson.

**Removed**
- Drunkenness (the need, its bar, alcohol detection, sobering up) and coffee (the extra fatigue restore) are gone completely.
- "Held items by Provisioning/Alchemy level" is gone. The cap on held meals, drinks and potions is now one flat number you choose (default 5).
- All emotes except two: a yawn at about 20% fatigue and an out-of-breath emote once at 10% fatigue. The per-need emote dropdowns and the emote-start slider are removed.
- Dead code: the unused rings display, old compact-layout code, one-time migrations.

**New**
- Hunger, thirst and fatigue are three independent bars, plus a separate items-held bar. Each is its own window: drag to move, drag the edge (or use sliders) to resize. Lock option, hide-icons option, per-bar colour, reset button.
- Held-items bar shows food, drink and potions on one line, with no background. Optional icon view: one icon per held slot, full = held, greyed = free slot (setting "Items-held bar: show icons instead of numbers"; needs a cap of 10 or less).
- The sickness bar is removed. Disease screen tints and the optional text window still show diseases.

**Included from earlier work**
- Per-quality meal multipliers, difficulty presets (Easy/Normal/Hard), found/stolen food and potions count (potions cure only part of the time), fatigue recovery speeds (sitting/sleeping capped at 2 minutes), usable food highlighted and sorted to the top of the gamepad inventory, hover tooltips that can no longer throw errors in gamepad mode.

**Upgrade note**
- Saved variables are new (`SurvivalModeSavedVars`), so settings start fresh. The old addon folder (RealisticNeedsAndDiseases) can be deleted; the debug command is now `/survival`, and the keybind must be set again.
