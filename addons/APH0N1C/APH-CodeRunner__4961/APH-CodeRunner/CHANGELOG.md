### Version 2026.12.09.01.04 [ December 9th 2026 ]
*   **Technical Style & Logic:**
    *   The window uses a plain scene fragment, so it can't pass add-on taint to the next screen.
    *   Fonts follow gamepad mode on PC. (console only before)
    *   Errors from the add-on's own window show under Errors, first line in chat when Chat Logs is on.
    *   Fixed an error when the name before a . or : in the editor is a private game function.
    *   Code that reads a private game function gets the game's error at its own line.
    *   An error in a run's stop function shows under Errors now, instead of being dropped.

### Version 2026.10.18.01.41 [ October 18th 2026 ]
*   Initial public release.
