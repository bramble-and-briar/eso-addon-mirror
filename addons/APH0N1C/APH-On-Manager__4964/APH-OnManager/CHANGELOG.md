### Version 2026.12.09.01.04 [ December 9th 2026 ]
*   **Gamepad:**
    *   Added options entries and keybinds on PC in gamepad mode.
    *   Added By Author to the Filter picker in gamepad mode.
    *   Add-ons with a broken dependency (missing, disabled, out of date) show red on keyboard and gamepad; the toggle still works.
    *   Save size, library and add-on counts moved above the Add-Ons title in gamepad mode, clear of the keybind buttons.
    *   The right stick reaches the screen behind the category name dialog, as in the game's own dialogs.
*   **Add-Ons Menu:**
    *   (Potential fix for @daimon's report I still need more info here as it doesn't really happen on my environment.)
    *   Fixed a possible freeze opening the Add-Ons menu. (bottom checkboxes moved inside the game's layout event)
    *   Opens faster with many add-ons, since finding one by name no longer walks the whole list.
    *   Each add-on's known data is looked up once per check, not twice.
    *   With PerfectPixel, the red Custom Keybinds Set count sits on its Add-ons, Libraries and Save Size line, in its font.
*   **Bug Report:**
    *   Added Settings section: Auto Disable Unused, Suppress Lua Errors, Priority Save On Demand, Saved Variable Alerts and Enable Switching.
    *   Added Add-on Data section: the data tables' build date and add-on and library counts. (PC, console and total)
    *   Works in gamepad mode on PC, with button hints, sticks to move and resize it, and Options on Y.
    *   /aombugreport works on console too, with the same controller options.
*   **Error Alerts:**
    *   An error that repeats every frame shows at most 3 alerts per add-on every 10 seconds and counts as one bug.
    *   An error in code another add-on runs, such as an APH-CodeRunner box, names that code and leaves the add-on unmarked.
    *   Error capture starts once APH-On Manager has loaded, not while its file loads.

### Version 2026.10.18.01.41 [ October 18th 2026 ]
*   Initial public release.
