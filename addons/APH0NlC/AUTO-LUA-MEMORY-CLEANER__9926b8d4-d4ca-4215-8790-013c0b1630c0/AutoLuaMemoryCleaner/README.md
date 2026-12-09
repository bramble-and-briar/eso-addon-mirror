<div align="center">

# Auto Lua Memory Cleaner

*A lightweight, event-driven background memory cleaner for The Elder Scrolls Online.*

![Version](https://img.shields.io/badge/version-2026.12.09.01.04-9CD04C?style=flat-square)
![ESO API](https://img.shields.io/badge/ESO%20API-101051%20%7C%20101052-00FFFF?style=flat-square)
![License](https://img.shields.io/badge/license-All%20Rights%20Reserved-fa9c1b?style=flat-square)
![Platform](https://img.shields.io/badge/platform-PC%20%7C%20Xbox%20%7C%20PlayStation-FF69B4?style=flat-square)

![Memory Cleaned announcement after an automatic cleanup](.github/assets/ALC-CLEANING-VID.gif)

</div>

## Dependencies

Requires **[LibAPH](https://www.esoui.com/downloads/info4917-LibAPH.html)** (shared helper library, hard dependency).

Optionals for additional features:
- **[LibAddonMenu-2.0](https://www.esoui.com/downloads/info7-LibAddonMenu-2.0.html):** required for the PC Settings Menu.
- **[LibHarvensAddonSettings](https://www.esoui.com/downloads/info584-LibHarvensAddonSettings.html):** required for the Console Settings Menu.

Without the optional dependencies, the addon still runs entirely independently and can be controlled via built-in slash commands as a standalone utility.

## Why use this over other memory cleaners?

Most memory cleaners run a fixed-interval `OnUpdate` timer that pings your memory every few seconds, looping endlessly from the moment you log in. Some skip the check while you're in combat, but not all do - and some still print a memory info line on every tick, in combat or out. Most are also built before console APIs existed, and only track `collectgarbage` (ignoring console UI limits).

Auto Lua Memory Cleaner is event-driven first: real triggers (exiting combat, entering a menu, a low-memory warning) do almost all the work. There's still a lightweight ~5-second fallback poll (one cheap number comparison, not a full scan or UI rebuild) to catch you standing around doing nothing else, but that's a fraction of the constant polling most other memory cleaners run outright.

## Features

- **Near-Zero Idle Footprint:** most checks run only on real triggers - loading screens, exiting combat state, entering a menu - backed by a lightweight ~5-second fallback poll so standing idle is still covered without a heavy constant loop.
- **Smart Combat Lockout:** blocks the automatic threshold-based cleanup from running while you're in combat, preventing mid-fight frame drops *(imagine crashing in the middle of your Trifecta, or God Slayer run!)* - the only exception is for a console low-memory event, where the risk is an outright forced reload. *(If you are using "Vanilla" as the cleanup mode, memory management is left entirely to the game engine and may not prevent the forced reload - this addon does not touch how the base-game cleanup works.)*
- **(PC & Console) Support:** automatically adapts to your hardware specific memory rules. On PC, it helps you stay safely below the 512MB performance "soft limit" to prevent UI lag and stuttering. On Console, it safely monitors the strict 100MB hardware memory pool to prevent the game from forcefully reloading your UI.
- **Console Low-Memory Guard:** at 70 MB of add-on memory, where the game warns that it is low, ALC cleans in small steps every frame until memory is back under 65 MB. It ignores your threshold, minimum growth and delay for this, uses only a few milliseconds of each frame and keeps going in combat.
  - Above 80 MB, when small steps can't bring memory down, it also runs a Deep Clean, at most every 5 seconds. The game turns add-ons off at about 90 MB.
  - With Reload When Add-On Memory Is Almost Full on (off by default), ALC asks to reload the UI once memory has stayed above 85 MB for 10 seconds (no answer within 5 seconds means no). At 88.5 MB, or sooner when memory will reach 89.5 MB within a second, it saves every add-on's data and reloads right away.
  - If a reload doesn't bring memory down, ALC asks you to restart the game. Turn off the add-on holding that memory or it will happen again: no garbage collector, the game's own included, can free memory an add-on still holds.
- **Reload After Loading Screen When Memory Is Bloated (PC & Console):** off by default. After a loading screen, if memory is still above the threshold after a full cleanup, ALC saves every add-on's data and reloads the UI, at most once per Minimum Time Between Reloads (60 minutes by default). It never reloads in trials, arenas, group dungeons, the Infinite Archive, battlegrounds, Cyrodiil, Imperial City or duels, or while queued for an activity.
- **Reload When AFK (PC & Console):** off by default. After the AFK time (10 minutes by default, 3 to 15) standing still on the HUD, ALC saves every add-on's data and reloads the UI, then waits until you move before it can do it again. Moving, opening a menu or combat starts the time over. It never reloads in the activities above.
- **Garbage Check:** When memory is under the threshold, ALC still runs a Background cleanup once per Lua Cleanup Delay to catch garbage (never in combat or with Vanilla), once Lua memory has grown by the Min. Growth Since Last Cleanup sliders (5 MB or 10% by default). With Garbage Check Ignores Min. Growth on (off by default) it runs every Lua Cleanup Delay without waiting for growth. It shows in chat and as an announcement only with Garbage Check CSA & Chat Logs on (off by default).
- **Cleanup Method:** pick how ALC clears Lua memory. Automatic (Recommended, the default) picks the best method each time. Background cleans up in small steps over several frames with no stutter. Vanilla leaves it to the game engine. Aggressive runs one full pass (a minor stutter) and Deep Clean runs two (a short freeze).
- **Other Add-ons:** Their LibAPH cleanups show in the window and chat too.
- **Single-Pass Engine Sweep:** a single blocking garbage collection cycle that forces execution of pending `__gc` hooks and clears out orphaned weak tables in one pass, with a smaller chance of catching every ready collectible garbage.
- **Double-Pass Engine Sweep:** two garbage collection passes, so every pending `__gc` hook runs and orphaned weak-table entries are cleared from the add-on's Lua heap.
- **Background Sweep:** spreads the same garbage collection work across many game frames instead of running it all at once, so the addon's Lua heap gets cleaned without any single-frame pause large enough to notice *(the trade-off: a full sweep takes a little longer to finish)*.
- **Module Manager:** soft-disable optional feature files when not needed to save up on CPU usage - re-enable any of them anytime via slash command or the dedicated Module Manager settings.

## Usage & Core Settings

- **Auto-cleanup:** runs silently based on your thresholds.
- **Cleanup threshold:** separate sliders for PC (Lua heap MB) and Console (addon memory pool MB).

## Slash commands

| Command | Effect |
|---|---|
| <kbd>/alc</kbd> | List all commands in chat |
<details>
<summary>Show all commands</summary>

| Command | Effect |
|---|---|
| <kbd>/alcon</kbd> | Toggle Auto Lua Cleanup |
| <kbd>/alcclean</kbd> | Force a manual Lua cleanup |
| <kbd>/alcpoolreload</kbd> | Toggle Reload After Loading Screen When Memory Is Bloated |
| <kbd>/alcpoolconfirm</kbd> | Toggle Ask Before Reloading After a Loading Screen |
| <kbd>/alccleanupmode</kbd> | Switch the Cleanup Method |
| <kbd>/alcui</kbd> | Toggle the status UI |
| <kbd>/alclock</kbd> | Lock/unlock the UI |
| <kbd>/alcreset</kbd> | Reset UI position |
| <kbd>/alccsa</kbd> | Toggle center-screen announcements |
| <kbd>/alclogs</kbd> | Toggle chat logs |
| <kbd>/alcwizard</kbd> | Re-run the Setup Wizard |
| <kbd>/alclibwarn</kbd> | Toggle Library Warning Messages |
| <kbd>/alcbugreport</kbd> | Open the bug report copy box |
| <kbd>/alcdelvars</kbd> | Reset all settings to defaults |
| <kbd>/alcunloadwizard</kbd> | Toggle unload the Wizard module |
| <kbd>/alcunloadmenu</kbd> | Toggle unload the Menu module |
| <kbd>/alcunloadmigration</kbd> | Toggle unload the Migration module |
| <kbd>/alcunloadui</kbd> | Toggle unload the UI module |

</details>

## System Limits

**Engine Limits & Shared Memory:** because the ESO engine manages memory dynamically in a single global pool, we must rely on smart, threshold-based sweeping rather than passive monitoring. Addons do not run in isolated sandboxes. It is technically impossible to accurately track memory usage per individual addon without breaking shared libraries and cross-addon communication.

**Important Note On Memory Usage** <sub>*(PC & Console)*</sub>: unlike PC, where memory scales dynamically with a ~512 MB "soft limit" for UI lag, consoles have a strict 100 MB hardware memory pool for addons. Reaching the console cap will often cause the game to forcefully reload your UI or result in "Out of Memory" crashes.

If a reload on console frees less than 0.5 MB of the pool (this can happen after switching between the keyboard and console UI), ALC says so instead of reporting a cleanup: ESO keeps that memory until the game is restarted, so ALC stops reloading for it until the next game launch.

> [!WARNING]
> This add-on clears background garbage to keep you under those limits, but it can't lower memory that heavy add-ons are still holding. If memory stays high after a manual cleanup, turn off a few large add-ons.

### Does it increase FPS?

No. Nothing here touches rendering, so your frame ceiling is unchanged.

What it protects is the frames you already have. A Lua garbage collection pass costs frame time, and the larger the heap the longer that pause runs. Left alone, the collector picks its own moment, which can be mid-fight. Auto Lua Memory Cleaner collects during dead time instead: a loading screen, the moment you drop out of combat, opening a menu. Keeping the heap small also keeps each pass short.

On Console the same idea covers the 100 MB pool. Clearing it while you are already sitting in a wayshrine loading screen puts the UI reload there, instead of mid-dungeon.

### Does it fix ping or lag spikes?

No. Ping (network latency) and FPS are separate systems - one measures how fast your computer talks to the server, the other how fast your CPU/GPU draw frames - and this addon only ever touches the Lua heap and, on console, the addon memory pool. It never reads or changes your connection.

Server-side or network lag can feel identical to a frame-rate drop, but a Lua memory cleaner has no effect on it, because the cause isn't memory. If your performance dropped along with your connection or the server's condition rather than your addon list, this addon will not be the fix.

### Do You Actually Need This? <sub>*(PC & Console)*</sub>

> [!IMPORTANT]
> **NO.** If your total Lua memory usage consistently stays below 300 MB on PC *(with an SSD)*, or below 70 MB on Console, the native ESO engine is usually efficient enough on its own. This addon is specifically built for:

- **Power Users:** players with dozens of heavy addons pushing memory limits.
- **Console Players:** players already pushing to the 100 MB hardware cap.
- **Performance Freaks / Low-End Users:** anyone wanting manual control over when memory is cleared.

> [!WARNING]
> **Console Testing Notes:** This addon was developed and tested on **PC / Steam Deck** *(using Force Console Flow for console testing)*.

## License

Copyright © 2025-2026 @APHONlC. All rights reserved. See LICENSE.md

> [!NOTE]
> This add-on is not created by, affiliated with, or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.

For permissions or inquiries, contact @APHONlC on ESOUI.

## Credits

I would like to thank the following, for providing resources and their awesome projects:

- [ESOUI Wiki](https://wiki.esoui.com/Main_Page)
- [ESO Forums](https://forums.elderscrollsonline.com/en/discussion/689370/libharvensaddonsettings-to-libvotan-change-guide)
- [@sirinsidiator](https://github.com/esoui/esoui)
- [@Flat-Badger-1971](https://www.esoui.com/downloads/info4074-ESOluaAPIintellisenseforVisualStudioCode.html)
- [@sirinsidiator & @Seerah](https://www.esoui.com/downloads/info7.html) <sub>*(LibAddonMenu-2.0)*</sub>
- [@Harven & @votan](https://www.esoui.com/downloads/info584.html) <sub>*(LibHarvensAddonSettings)*</sub>
- [@SinusPi, @merlight, @Rhyono, @Dolgubon](https://www.esoui.com/downloads/info1624.html) <sub>*(Zgoo High Isle)*</sub>
- [@Baertram](https://www.esoui.com/downloads/info2601.html) <sub>*(Mer Torchbug - Fixed and Improved "Variable inspector/Scripts/Events/and more")*</sub>

**Inspired the idea of automatic Lua memory cleanup:**

- [Shissu's LUA Memory](https://www.esoui.com/downloads/info883-ShissusLUAMemory.html)
- [Memory Garbage Collector](https://www.esoui.com/downloads/info4086-MemoryGarbageCollector.html)

**Testers & Suggestions:**

<!-- TESTERS:START -->
- @phlupp89
- @Drakius192
- @SeablueSky
- @HeyIt'sAmber
- @Lily
<!-- TESTERS:END -->

**Check out my other addons/projects:**

- [Auto Lua Memory Cleaner](https://www.esoui.com/downloads/fileinfo.php?id=4388#info)
- [Permanent Memento](https://www.esoui.com/downloads/fileinfo.php?id=4116#info)
- [Tamriel Trade Center, HarvestMap, ESO-Hub, ESOUI Auto-Updater](https://www.esoui.com/downloads/fileinfo.php?id=3249#info) <sub>*(Linux, macOS, SteamDeck, & Windows)*</sub>
- [APH Search](https://www.esoui.com/downloads/fileinfo.php?id=4965#info)
- [APH-On Manager](https://www.esoui.com/downloads/fileinfo.php?id=4964#info)
- [APH Profiler](https://www.esoui.com/downloads/fileinfo.php?id=4963#info)
- [APH FPS Graph](https://www.esoui.com/downloads/fileinfo.php?id=4962#info)
- [APH CodeRunner](https://www.esoui.com/downloads/fileinfo.php?id=4961#info)
- [Character Bound Item Hider](https://www.esoui.com/downloads/fileinfo.php?id=4922#info)
- [One APH a Time](https://www.esoui.com/downloads/fileinfo.php?id=4923#info)
- [ALC Benchmark](https://www.esoui.com/downloads/fileinfo.php?id=4960#info)
- [LibAPH](https://www.esoui.com/downloads/fileinfo.php?id=4917#info)

If you like the addon and are considering donating, here's a link. Thank you!

[![Buy Me A Coffee](https://img.shields.io/badge/Support-Buy%20Me%20A%20Coffee-FFDD00?style=flat&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/aph0nlc)

### Bug Reports

If you encounter any issues, please submit a report [here](https://www.esoui.com/portal.php?id=360&a=listbugs)

For feature requests, please submit them [here](https://www.esoui.com/portal.php?id=360&a=listfeatures)
