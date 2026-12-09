### Version 2026.12.09.01.04 [ December 9th 2026 ]
*   **Technical Style & Logic:**
    *   Reading a recording uses LibAPH's adaptive frame budget instead of setting it for every add-on. (older LibAPH: as before)
    *   Fonts follow gamepad mode on PC. (console only before)
    *   A window open in gamepad mode on PC takes the controller, as on console.
    *   The results window shares the controller with other APH windows and takes it back when they close.
    *   The results window keeps its wider gamepad size on PC.
    *   Less work for the REC clock each second.
    *   Profile UI load works on console too now: the scan starts when APH-Profiler loads, so add-ons that load before it are left out.
    *   It stops 2 s after you are back in game, or as soon as add-on memory reaches the console stop.
    *   A memory stop during the load names the add-on that had just loaded.
    *   The results, timeline and load times windows keep their own spot and size in keyboard and gamepad mode on PC.
    *   Each saved scan notes whether it ran on console or in gamepad mode, so APH-On Audit can tell scans apart.
*   **Technical Style & Logic:**
    *   Fixed tooltips in a fixed-size box; they fit their text and only wrap at the widest size.
    *   Fixed a timed PC scan stopping after a second when Lua memory started over 225 MB.
    *   A console scan stopped for add-on memory says why in chat, even with Chat Logs off.
*   **Settings Menu:**
    *   Send Runs to LibDebugLogger only shows when LibDebugLogger is installed and on, instead of greyed out.
    *   Added links at the end of the settings on console. (the ones PC shows at the top)
    *   Added Keep the results window open while scanning: the window and its Stop button stay up, and only a timed scan's countdown updates, once a second.
    *   Added Don't save scans: a finished scan shows until you reload, log out or quit, and none of it is saved.
    *   Added Start/Stop Scan keybind. (unbound)
    *   Added Bug Report button at the top of the settings.
    *   Section titles and buttons are coloured.
    *   Settings need LibAddonMenu-2.0 r43 or newer on PC and LibHarvensAddonSettings 2.2.0 or newer on console.
### Version 2026.10.18.01.41 [ October 18th 2026 ]
*   Initial public release.
