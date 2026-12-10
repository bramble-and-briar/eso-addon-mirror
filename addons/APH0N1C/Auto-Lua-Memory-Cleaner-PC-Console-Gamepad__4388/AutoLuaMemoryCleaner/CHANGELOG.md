### Version 2026.12.09.01.04 [ December 9th 2026 ]
*   **Technical Style & Logic:**
    *   The status window uses a plain scene fragment, so it can't pass add-on taint to the next screen.
    *   Less work building the status window's memory text.
    *   The memory display keeps its own spot, size and scale in keyboard and gamepad mode on PC.
*   **Gamepad:**
    *   Move UI (Sticks) is Move and resize UI (Sticks) now: the left stick resizes the memory display.
*   **Bug Report:**
    *   Added Cleanup Method to the Settings part.
    *   Added Memory Usage section with Lua and add-on pool memory, on by default.
    *   Added every setting, sliders included, to the Settings part in settings menu order.
    *   Opens on console and in gamepad mode on PC, with stick controls and Options on Y.
    *   /alcbugreport and /alcbug work on console too now.
*   **Settings Menu:**
    *   Added links at the end of the settings on console. (the ones PC shows at the top)
    *   Added Background Opacity (%) for the memory display, kept per mode on PC.
*   **Defaults:**
    *   PC Lua Threshold starts at 300 MB. (200 MB before)
    *   Min. Growth Since Last Cleanup starts at 5 MB and 10%. (2 MB and 5% before)
    *   Saved settings keep their values; RESET TO DEFAULTS picks up the new ones.

### Version 2026.10.18.01.41 [ October 18th 2026 ]
*   **Memory Cleanup:**
    *   Automatic cleanups are skipped when Lua memory grew less than the new Min. Growth Since Last Cleanup sliders allow (2 MB or 5% by default), in every cleanup method. A line under the sliders shows how much growth the next cleanup needs.
    *   Entering combat stops a Background cleanup, and it finishes after combat.
    *   When memory is under the threshold, ALC still runs a Background cleanup once per Lua Cleanup Delay to catch garbage (not in combat), once Lua memory has grown by the Min. Growth Since Last Cleanup sliders (2 MB or 5% by default). It shows in chat and as an announcement, marked Garbage Check, only with the new Garbage Check CSA & Chat Logs on (off by default).
    *   Added Garbage Check Ignores Min. Growth (off by default): with it on, the garbage check runs every Lua Cleanup Delay without waiting for the Min. Growth sliders.
*   **Low Memory Protection:**
    *   On console, when add-on memory reaches 70 MB, where the game warns that it is low, ALC now cleans in small steps every frame until it is back under 65 MB (Before, it ran a single cleanup when the game warned: a Deep Clean with Automatic, otherwise the method you picked), in every cleanup method. It ignores the threshold, the minimum growth and the cleanup delay while it does, uses about 2 ms of each frame (up to 6 ms as memory nears 90 MB, never more than the game leaves free for add-ons), and keeps going in combat. Above 80 MB, when the small steps cannot bring memory down, it also runs a Deep Clean, at most every 5 seconds. ALC uses LibAPH's low-memory rescue, so every add-on that starts one shares a single rescue.
    *   Added Reload When Add-On Memory Is Almost Full (console, off by default). The game turns add-ons off at about 90 MB of add-on memory, so if it stays above 85 MB for 10 seconds ALC asks whether to reload the UI (5 seconds to answer), and at 88.5 MB, or sooner when memory is climbing fast enough to reach 89.5 MB within a second, it saves every add-on's data and reloads right away. If the reload does not bring it below 85 MB, ALC asks you to restart the game.
    *   Added Low Memory CSA & Chat Logs (console, off by default). With it on, each low-memory step (cleaning started, memory back down, almost full, reloading, reloaded) shows a short announcement and the full message in chat, whatever Center Screen Announcements and Chat Logs are set to.
*   **Memory Pool Cleanup:**
    *   Auto Pool Cleanup After Travel is now Reload After Loading Screen When Memory Is Bloated, on PC and console, off by default. After a loading screen, if memory is still above the threshold after a full cleanup, ALC saves every add-on's data and reloads the UI (Console Pool Threshold on console, the new PC Reload Threshold (MB) on PC, 500 MB by default). It never reloads in trials, arenas, group dungeons, the Infinite Archive, battlegrounds, Cyrodiil, Imperial City or duels, or while queued for an activity.
    *   Added Minimum Time Between Reloads (Minutes), 10 to 180 (60 by default), for Reload After Loading Screen When Memory Is Bloated.
    *   Added Reload When AFK (PC and console, off by default) with AFK Time Before Reload (Minutes), 3 to 15 (10 by default). After that long standing still on the HUD, ALC saves every add-on's data and reloads the UI, then waits until you move before it can do it again. Moving, opening a menu or combat starts the time over, and it never reloads in the activities above.
*   **Settings Menu:**
    *   Reload When Add-On Memory Is Almost Full is console only, and the PC Pool Threshold slider is gone.
    *   The Lua Cleanup Delay slider now starts at 5 seconds instead of 30.
    *   The Pool Cleanup Delay slider is now Reload Delay (Seconds), and the setup wizard's default is now 3 seconds, the same as the settings default.

### Version 2026.10.07.17.24 [ October 7th 2026 ]
*   **Memory Cleanup:**
    *   Cleanups from other add-ons that use LibAPH show in the window, chat logs and announcements.
*   **Slash Commands:**
    *   /alcon, /alccsa, /alclogs, /alcui and /alclock now say what they switched on or off.
    *   /alclock and /alcreset are hidden while Show UI is off, and /alcpoolconfirm while Auto Pool Cleanup After Travel is off.
*   **Settings Menu:**
    *   The status window settings and the Auto Pool Cleanup After Travel Confirmation checkbox only appear while their setting is on.

### Version 2026.10.07.07.01 [ October 7th 2026 ]
*   **Cleanup Method:**
    *   Update Automatic cleanup method, now the default: it picks the best method for each cleanup.
    *   Added Vanilla, which leaves memory management to the game engine.
    *   Chat, the center-screen message and the status window show which method Automatic picked; the status window shows it for 3 seconds.
    *   Fixed the Cleanup Method dropdown showing empty text after switching methods.
*   **Technical Style & Logic:**
    *   The status window refreshes once a second only while it is on screen, instead of checking every frame, and only re-measures its width when the text layout changes.

### Version 2026.10.06.08.01 [ October 6th 2026 ]
*   **Technical Style & Logic:**
    *   Now depends on LibAPH, a shared helper library for my addons.
    *   Added a Module Manager - the Wizard, Menu, Migration, and UI modules can each be soft-disabled independently (/alcunloadwizard, /alcunloadmenu, /alcunloadmigration, /alcunloadui).
    *   New Codebase changes, various stability and settings-menu fixes across PC and Console and language localization support.
    *   Updated the Versioning.
*   **Memory Pool Cleanup:**
    *   Added Auto Pool Cleanup After Travel - watches for you traveling and reloads the UI afterward if the addon memory pool is worth clearing, or if you set a specific custom threshold for clearing. It only reloads when the pool has also grown since login or the last reload, so it never reloads for nothing.
    *   Improved the accuracy of the Pool Cleanup report with an adaptive re-check.
    *   Added Cleanup Method - Automatic (the default) picks the best of them each time and says which one it used, Background cleans up in small steps over several frames, so clearing a big Lua heap no longer have micro-stutters for the game, Vanilla leaves memory to the game engine; Aggressive and Deep Clean run one or two full passes. /alccleanupmode switches between them.
*   **UI & Console Updates:**
    *   Added a Setup Wizard on first install to ask your preferences.
    *   Added LibHarvensAddonSettings support for the console Settings Menu.
    *   Fixed Chat output on console for slash commands.
    *   Added a Library Warning Messages toggle to enable or disable the optional-library popup, screen announcement, and chat reminder (/alclibwarn).
    *   Updated the optional-library chat and screen announcement messages to clearly state whether LibAddonMenu or LibHarvensAddonSettings is missing, disabled, or outdated, with the popup and screen announcement (shown only once).
    *   Updated settings-menu submenus remembering whether they were left open or closed across a reload (PC only).
    *   Added a warning icon and a confirmation to Reset UI Position, Reset UI Size and Reset to Defaults.
*   **General Additions:**
    *   Updated Bug Report.
    *   Removed Live statistics in favor of Client information for easier bug tracking and stability.
    *   Removed the script profiler, memory graph, session history, FPS/ping/frame-time trackers and the cleanup percentage bar, along with their slash commands and the LibCombatAlerts dependency.
    *   Updated Savedvariables: settings from 0.0.8 are reset to defaults once on first login, with a chat message.

### Version 2026.03.26.21.30 [ March 26th 2026 ]
*   **Technical Style & Logic:**
    *   Improved Addon Code for better readability.
    *   Updated Internal Function Calls to standardized dot notation for better consistency.
    *   Optimized Console Thresholds by lowering the default cleanup trigger to 60MB (existing users are auto-migrated to the new cleanup threshold).
    *   Improved Memory Tracking Accuracy by separating logical Lua memory from the physical Console Memory Pool across the UI and graph.
*   **UI & Scene Manager:**
    *   Added Gamepad UI Movement via LibCombatAlerts to allow PS5/Xbox users to move all ALC windows with the Right Stick.
    *   Fixed the Scene Manager Override Bug that forcefully unhid the ALC UI by implementing strict fragment queries.
*   **Profiler & Diagnostics:**
    *   Introduced a Dynamic Severity Color Scale that automatically colors profiler scan results from gray to red based on their actual execution time.
    *   Improved Time Formatting to dynamically convert milliseconds into seconds, minutes, or hours.
    *   Optimized Console Profiling and reduced the scan time to 30 seconds.
    *   Implemented an Emergency Stop for console users that forcefully halts the profiler at 80MB and priority-saves partial data to prevent a hard UI crash.
    *   Added Specific Addon Exclusions and Libraries filtering submenus to filter profiler scans without needing to disable addons.
    *   Implemented a Combat Safety Delay to pause the profiler from saving results if you are in combat, preventing in-game calculation freezes during combat scenarios.
    *   Added a Profiler Results window inside the settings to display and save the complete list of all scan results.
*   **General Additions:**
    *   Added a Reset Button to safely wipe settings to default.
    *   Added new slash commands /alcprolist and /alcprostop.

### Version 2026.03.17.21.30 [ March 17th 2026 ]
*   **Performance & API Updates:**
    *   Updated API to 101049.
    *   Optimized Event Dormancy to unregister background calls when sub-features are disabled.
    *   Changed the performance-first defaults: the Graph, Chat Logs and Trackers start OFF.
    *   Optimized Priority Save logic to only trigger when statistics tracking is active.
    *   Added a Track Statistics toggle (defaulted to OFF) for a more lightweight UX.
    *   Added KB formatting for smaller memory cleanup reports.
    *   Auto-Migration: new performance defaults automatically apply to existing users upon update.
*   **UI & Console Updates:**
    *   Added Console Positioning Sliders to allow PS5/Xbox users to move the UI (thanks to @Lily for the suggestion).
    *   Introduced a Detachable Memory Graph Module (movable & lockable position).
    *   Implemented Dynamic Visual Graph UI for real-time system monitoring.
    *   Added a Dynamic Percentage Bar to indicate cleanup proximity based on user thresholds.
    *   Added a Global Rendering Option to keep the UI visible while navigating menus.
*   **Profiler Module & Dependency Warning:**
    *   Added a Script Profiler Module to identify laggy addons via 60-second performance scans.
    *   Added Optional Dependency Warning popups for missing or outdated LibAddonMenu-2.0.
*   **Advanced Diagnostics & Session Tracking:**
    *   Introduced a Detachable Session History UI to view previous session data.
    *   Added Independent Session Data Logging for Peak, Average, and Final (Last Seen) states.
    *   Added 21 new slash commands for full control over all diagnostic modules.

### Version 2026.03.02.21.30 [ March 2nd 2026 ]
*   **General Updates:**
    *   Improved cleanup routine checks for the built-in ALC logic.
    *   Improved console event listener for more stability.
    *   Changed LibAddonMenu-2.0 to an optional dependency. Core cleanup and /alc slash commands now work as a standalone utility.
    *   Note: without the dependencies you can still run the addon independently and control its settings via built-in slash commands. Install the library if you want the settings GUI.

### Version 2026.02.27.21.30 [ February 27th 2026 ]
*   **UI & Slash Command Updates:**
    *   Adjusted CSA messages to prevent text from being cut off.
    *   Updated memory formatting to display MB, GB, or TB on the UI statistics panel.
    *   Added a "Combat" state indicator to the draggable UI.
    *   Updated the minimum memory reporting threshold to 0.01 MB.
    *   Increased menu interaction memory check delay from 2s to 6s.
    *   Updated slash commands and /alc output for better readability.
    *   Updated settings menu tooltips to reflect command changes.

### Version 2026.02.17.21.30 [ February 17th 2026 ]
*   **Data & Performance:**
    *   Added a "Live Statistics" panel to track memory usage and freed memory data.
    *   Added Automatic Data Migration to prune obsolete SavedVariables from v0.0.1 through v0.0.3.
    *   Added "Priority Save" for background SavedVariables to protect data during unexpected game closures.

### Version 2026.02.16.21.30 [ February 16th 2026 ]
*   Updated LibAddonMenu-2.0 minimum requirement to version 41.

### Version 2026.02.16.21.29 [ February 16th 2026 ]
*   Updated LibAddonMenu-2.0 to latest version requirement.

### Version 2026.02.16.21.28 [ February 16th 2026 ]
*   Initial public release.
