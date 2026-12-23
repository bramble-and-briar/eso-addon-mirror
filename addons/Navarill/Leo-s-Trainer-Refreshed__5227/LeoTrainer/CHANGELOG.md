# LeoTrainer Changelog

## v2.3.5 (2026-12-22)

* **Extraction animation UI fix:** Added a short breather after Smithing deconstruction/refinement and Enchanting extraction so tab switches to Creation wait for the base-game extraction animation to finish, preventing `CraftingSmithingExtractSlotAnimation.lua` nil errors when running alongside PersonalAssistant Worker.

## v2.3.4 (2026-12-19)

* **Clean crafting station flow:** Removed all event hijacking and third-party hooks targeting Lazy Writ Crafter, LibLazyCrafting, and PersonalAssistant Worker so they run natively in their own order.
* **Smarter station coordination:** When LeoTrainer has no queued research, deconstruction, or crafting at a station, it stays out of the way. When it does have work, it waits for Lazy Writ Crafter and PersonalAssistant Worker to finish before running its own stages without blocking manual `Esc`.
* **Optional auto-exit setting:** Added an opt-in **Auto-exit station when finished** option in Settings (off by default) to automatically close the crafting station once LeoTrainer completes its work.
* **Mid-craft `Esc` re-entry fix:** Fixed a race condition where pressing `Esc` mid-craft and re-entering the same station could immediately kick you out before crafting the remaining queued items.

## v2.3.3 (2026-12-19)

* **Crafting pre-flight checks:** Checks backpack space, base materials, trait stones, and style materials before crafting, logging the exact missing material in chat instead of failing silently.
* **Bank deposit summary:** Prints a closing `Deposited X items.` message in chat once auto-deposit finishes.
* **No-reload settings toggles:** `Select all` and `Deselect all` in Settings now refresh character checkboxes immediately without requiring a `/reloadui`.
* **Duplicate-queue prevention:** `Fill all slots` now recognizes freshly crafted reserved items still in the trainer's backpack so re-running before banking won't queue duplicates.
* **Under the hood:** Fixed a minor `inStation` global scope leak in `LeoTrainer.lua`.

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