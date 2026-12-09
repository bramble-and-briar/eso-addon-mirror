### Version 2026.12.09.01.04 [ December 9th 2026 ]
*   **Technical Style & Logic:**
    *   Fonts follow gamepad mode on PC. (console only before)
    *   Graph, timeline and summary windows use the sticks in gamepad mode on PC, as on console, and swap controls with the mode.
    *   A window open in gamepad mode on PC takes the controller, as on console.
    *   Graph length and Count a stutter at are read when you change them, not every frame.
    *   Timeline header buttons fit their labels; the title hides when the header is short, and the minimum width grows if the buttons need it.
    *   The timeline's slice text makes less garbage.
    *   Console and PC gamepad mode: the button hints sit under the attached graphs instead of over them.
    *   Console and PC gamepad mode: detached FPS and ping graphs move on their own; the right stick click steps to each one.
    *   Options has Move the FPS graph and Move the ping graph while they are detached.
    *   Options has Resize the FPS graph and Resize the ping graph while they are detached.
    *   Console and PC gamepad mode: while resizing, the left stick click hint names the graph it moves to next.
    *   Attached graphs keep the numbers' width while you resize them, with the left stick or the mouse; detached graphs keep their own size.
    *   Windows and detached graphs keep their own spot and size in keyboard and gamepad mode on PC.
*   **Settings Menu:**
    *   Added links at the end of the settings on console. (the ones PC shows at the top)
    *   On console, notes sit in the tooltips of the settings they explain; a note with no setting after it stays a row.
    *   Added Bug Report button at the top of the settings.
    *   Section titles and buttons are coloured.
    *   Removed the notes under Timeline ping view and Record through loading screens and reloads.
    *   Settings need LibAddonMenu-2.0 r43 or newer on PC and LibHarvensAddonSettings 2.2.0 or newer on console.

### Version 2026.10.18.01.41 [ October 18th 2026 ]
*   Initial public release.
