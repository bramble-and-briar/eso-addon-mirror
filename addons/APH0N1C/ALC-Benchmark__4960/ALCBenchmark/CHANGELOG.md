### Version 2026.12.09.01.04 [ December 9th 2026 ]
*   **Technical Style & Logic:**
    *   Fonts, the status line and the timeline's row height follow gamepad mode on PC. (console only before)
    *   A window open in gamepad mode on PC takes the controller, as on console.
    *   ALL TEST and ALC ONLY TEST, and their commands, hide when the add-on they test isn't loaded.
    *   Shissu's LUA Memory without a saved delay: the benchmark runs the same full collection itself, since /slm clean stops with an error after it cleans.
    *   Less work each frame while a test runs, and the timeline's detail text makes less garbage.
    *   A phase's last sample and its End value come from one memory reading, so memory freed as the phase ends no longer marks the test as edited.
    *   The window keeps its own spot and size in keyboard and gamepad mode on PC.
*   **Bug Report:**
    *   Added Settings section with your test settings. (Advanced options included)
    *   Added Bug report to the ALC Benchmark menu, so it opens on console too.
    *   Works on console and in gamepad mode on PC, with stick controls and Options on Y.
    *   /alcbenchbugreport and /alcbenchbug work on console too now.

### Version 2026.10.18.01.41 [ October 18th 2026 ]
*   Initial public release.
