# LeoTrainer Changelog

## v2.3.2 (2026-12-13)

* **Station re-entry fix:** Fixed an issue where exiting and re-entering the same crafting station could skip auto-crafting.

## v2.3.1 (2026-12-13)

* **Leo's Altholic compatibility:** Fixed compatibility with original Leo's Altholic and Leo's Altholic (Fix), which track characters by name instead of Character ID.
* **SavedVariables cleanup:** Automatically converts any name-based entries in SavedVariables to Character IDs so your settings, craft queue, and bank reservations stay lined up.
* **Crafting & auto-research fixes:** Fixed an issue where crafting and auto-research could get skipped on alts because of ID/name mismatches.
* **Crafting station UI fix:** Fixed a base-game UI error (`CraftingSmithingExtractSlotAnimation.lua`) that could pop up when switching to the Creation tab at a crafting station.
* **Crash prevention:** Added safety checks so incomplete character data from Leo's Altholic won't cause Lua errors.

## v2.3.0 (2026-12-13)

* **No longer requires FCO ItemSaver:** LeoTrainer now tracks and reserves crafted research items on its own, so your alts grab their own gear and won't poach items meant for another character.
* **Plays nice with PersonalAssistant & Lazy Writ Crafter:** Fixed conflicts where PersonalAssistant would kick you out of a crafting station before LeoTrainer finished, or clash with LeoTrainer at the bank.
* **More reliable auto-banking:** Crafted research items now deposit cleanly in a single visit to the banker without items getting skipped or requiring you to reopen the bank.
* **Jewelry Crafting fixes:** Fixed issues with Jewelry trait research, item links, and auto-depositing jewelry.
* **Consolidated crafting station fixes:** Fixed hiccups when switching sets at Grand Master / consolidated crafting tables.
* **Better character tracking:** Characters are now tracked by their permanent ID instead of just their name (your existing data migrates automatically).
* **Clearer UI & general bug fixes:** Cleaned up Trainee/Trainer labels and tooltips, updated dependencies, and squashed several behind-the-scenes errors and UI glitches.